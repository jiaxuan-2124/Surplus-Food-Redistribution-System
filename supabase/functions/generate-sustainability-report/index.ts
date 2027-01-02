import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Return a JSON response.
function respond(data: object, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
    },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return respond({ error: "Method not allowed." }, 405);
  }

  try {
    // 1. Verify the logged-in user.
    const authorization = req.headers.get("Authorization");

    if (!authorization?.startsWith("Bearer ")) {
      return respond({ error: "Authentication required." }, 401);
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      {
        global: {
          headers: { Authorization: authorization },
        },
      },
    );

    const { data: { user }, error: authError } =
      await supabase.auth.getUser();

    if (authError || !user) {
      return respond({ error: "Invalid user session." }, 401);
    }

    // 2. Allow administrators only.
    const { data: isAdmin, error: roleError } =
      await supabase.rpc("is_admin");

    if (roleError || isAdmin !== true) {
      return respond({ error: "Administrator access required." }, 403);
    }

    // 3. Retrieve the Gemini API key.
    const apiKey = Deno.env.get("GEMINI_API_KEY");
    const model = Deno.env.get("GEMINI_MODEL");

    if (!apiKey || !model) {
      return respond({ error: "Gemini configuration missing." }, 500);
    }

    // 4. Receive calculated report metrics.
    const body = await req.json();

    const {
      totalMealsRescued,
      merchantRevenueRM,
      customerSavingsRM,
      collectionRatePercent,
      eligibleReservedPortions,
      missingOriginalPriceCount,
    } = body;

    const metrics = [
      totalMealsRescued,
      merchantRevenueRM,
      customerSavingsRM,
      collectionRatePercent,
      eligibleReservedPortions,
      missingOriginalPriceCount,
    ];

    // Validate the received values.
    if (
      !metrics.every(
        (value) =>
          typeof value === "number" &&
          Number.isFinite(value) &&
          value >= 0
      ) ||
      collectionRatePercent > 100 ||
      totalMealsRescued > eligibleReservedPortions ||
      !Number.isInteger(totalMealsRescued) ||
      !Number.isInteger(eligibleReservedPortions) ||
      !Number.isInteger(missingOriginalPriceCount)
    ) {
      return respond({ error: "Invalid report metrics." }, 400);

      // Verify that the pickup rate matches the supplied quantities.
      const expectedPickupRate = eligibleReservedPortions === 0
        ? 0
        : (totalMealsRescued / eligibleReservedPortions) * 100;

      if (
        Math.abs(collectionRatePercent - expectedPickupRate) > 0.01
      ) {
        return respond(
          { error: "Inconsistent pickup rate." },
          400,
        );
      }
    }

    // 5. Prepare instructions for Gemini.
    const prompt = `
You are a sustainability reporting assistant for SecondPlate,
a surplus food redistribution system in Malaysia.

Use only the following calculated system records:

Total food rescued: ${totalMealsRescued} portions
Merchant revenue recovered: RM ${merchantRevenueRM.toFixed(2)}
Customer living cost relief: RM ${customerSavingsRM.toFixed(2)}
Verified pickup rate: ${eligibleReservedPortions === 0
  ? "Not available"
  : collectionRatePercent.toFixed(1) + "%"}
Eligible reserved portions: ${eligibleReservedPortions}
Orders missing original prices: ${missingOriginalPriceCount}

IMPORTANT METRIC DEFINITIONS:

1. Total food rescued:
The total number of food portions successfully collected
through verified customer pickups.

2. Merchant revenue recovered:
Successful recorded payments from verified food collections.
This is revenue, not profit.

3. Customer living cost relief:
Savings calculated from recorded original food prices
and actual payments for eligible verified food collections.
Free food collections are included when original prices
are available.

4. Verified pickup rate:
Verified collected portions divided by non-cancelled
reserved portions, multiplied by 100.

5. Eligible reserved portions:
Includes reservations that may still be waiting for collection.
These portions are not necessarily collected portions.

REPORT REQUIREMENTS:

- Write a professional executive summary of 80 to 120 words.
- Use simple and understandable English.
- Include all four key performance metrics accurately.
- Explain the food redistribution and financial benefits.
- Relate the results to SDG 12.3, SDG 2 and SME sustainability.
- Provide one practical recommendation.
- Mention missing original prices only when the count is above zero.
- Return plain text without headings or markdown.

STRICT RULES:

- Explain that the results support SDG 12.3 and SDG 2 objectives,
  but do not prove that these goals have been achieved.
- Do not claim that national food waste or hunger has decreased
  because of SecondPlate.
- Do not invent statistics, trends or additional records.
- Do not change the provided numerical values.
- Do not estimate carbon emissions, methane or food weight.
- Do not claim that revenue is profit.
- Do not claim that all reserved portions have been collected.
- Do not associate customer savings with all reserved portions.
- Do not classify pending reservations as failed pickups.
- Do not describe the pickup rate as high, low, good or poor
  without a suitable benchmark.
- Do not claim that environmental impact has been measured.
- Recognise verified food redistribution as a recorded achievement.
- Describe recommendations as possible improvements,
  not proven outcomes.
- If there are no verified collections, clearly state that
  no verified food redistribution has been recorded yet.
`;

    // 6. Request an AI-generated summary.
    const response = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        body: JSON.stringify({
          contents: [
            {
              parts: [{ text: prompt }],
            },
          ],
          generationConfig: {
            temperature: 0.3,
            maxOutputTokens: 1024,
          },
        }),
        signal: AbortSignal.timeout(25000),
      },
    );

    if (!response.ok) {
      console.error("Gemini request failed:", response.status);
      return respond({ error: "AI report generation failed." }, 502);
    }

    const result = await response.json();

    const summary = result.candidates?.[0]?.content?.parts
      ?.filter((part: { thought?: boolean }) => !part.thought)
      ?.map((part: { text?: string }) => part.text ?? "")
      ?.join("")
      ?.trim();

    if (!summary) {
      return respond({ error: "No AI summary received." }, 502);
    }

    // 7. Return the generated summary to Flutter.
    return respond({
      summary,
      generatedAt: new Date().toISOString(),
    });

  } catch {
    return respond({ error: "Unable to generate AI report." }, 500);
  }
});