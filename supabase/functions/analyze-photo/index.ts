// Zaiqa · Edge Function "analyze-photo"
// Receives a photo (base64) and asks Google Gemini what is in it.
// It only DETECTS — saving, matching, calories and health checks happen in SQL.
//
// Secrets (Supabase → Edge Functions → Secrets):
//   GEMINI_API_KEY   required for real AI (without it: demo mode)
//   GEMINI_MODEL     optional, the model tried first (default "gemini-flash-latest")
//
// Reliability: Google's free tier often answers "model is overloaded / high demand" (503)
// or "too many requests" (429). We then wait a moment and SHIFT to the next model in
// MODELS, going round the list until one answers or ~110 s have passed.

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const TAGS =
  'sugar, refined_carb, starchy, high_fat, salt_high, red_meat, dairy, gluten, egg, peanut, tree_nut, seafood';

const INGREDIENT_FIELDS = `"name": simple common English name, singular (e.g. "Tomato", "Onion", "Yogurt", "Basmati Rice", "Chicken"),
"kcal_per_100g": number, "protein_g": number, "carbs_g": number, "fat_g": number (all per 100 g, raw),
"price_per_kg": typical Pakistani retail price in PKR per kg (number),
"tags": array using ONLY these codes where they apply: ${TAGS}`;

const DISH_PROMPT = `You are a Pakistani/desi food expert. Look at the photo of a cooked dish.
Return ONLY JSON with this shape:
{
 "is_food": boolean,
 "name": common name used in Pakistan, in English letters (e.g. "Chicken Karahi", "Daal Chawal"),
 "urdu_name": name in Urdu script,
 "category": one of "Salan","Chawal","Daal & Sabzi","Nashta","Chaat","Meetha",
 "meal_type": one of "Breakfast","Lunch","Dinner","Snack","Dessert",
 "emoji": one food emoji,
 "minutes": total cooking time (number),
 "serves": servings the recipe below makes (number),
 "outside_price_pkr": typical price in PKR to buy that many servings at a Pakistani restaurant (number),
 "confidence": 0..1,
 "ingredients": [ { ${INGREDIENT_FIELDS},
                    "grams": grams for the WHOLE recipe (number), "qty": household amount like "2 cups" or "4 medium",
                    "optional": true only for garnish } ],
 "steps": [ 4 to 7 short, clear cooking steps in English ],
 "substitutes": [ { "ingredient": name from the list, "substitute": what to use instead, "note": short tip } ]
}
Use realistic home-cooking amounts, include oil/ghee, salt and spices. If it is not food, set "is_food": false.`;

const INGREDIENTS_PROMPT = `You are a kitchen assistant in Pakistan. Look at the photo of raw food items
(fridge, counter, shopping bag). List every distinct food ingredient you can see.
Return ONLY JSON:
{ "items": [ { ${INGREDIENT_FIELDS}, "confidence": 0..1 } ] }
Do not list containers or brands. Use singular names. If you see no food, return { "items": [] }.`;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
}

// Used when GEMINI_API_KEY is not set, so the whole app can still be tested.
function demo(mode: string) {
  if (mode === 'ingredients') {
    return {
      demo: true,
      items: [
        { name: 'Tomato', confidence: 0.95 },
        { name: 'Onion', confidence: 0.93 },
        { name: 'Potato', confidence: 0.9 },
        { name: 'Egg', confidence: 0.88 },
        { name: 'Yogurt', confidence: 0.7 },
      ],
    };
  }
  return {
    demo: true,
    is_food: true,
    name: 'Chicken Tikka',
    urdu_name: 'چکن تکہ',
    category: 'Salan',
    meal_type: 'Dinner',
    emoji: '🍢',
    minutes: 45,
    serves: 4,
    outside_price_pkr: 1800,
    confidence: 0.8,
    ingredients: [
      { name: 'Chicken', grams: 800, qty: '800 g', kcal_per_100g: 165, protein_g: 20, carbs_g: 0, fat_g: 9, price_per_kg: 760, tags: [] },
      { name: 'Yogurt', grams: 150, qty: '¾ cup', kcal_per_100g: 61, protein_g: 3.5, carbs_g: 4.7, fat_g: 3.3, price_per_kg: 320, tags: ['dairy'] },
      { name: 'Ginger Garlic Paste', grams: 30, qty: '2 tbsp' },
      { name: 'Tikka Masala', grams: 40, qty: '1 packet', kcal_per_100g: 300, protein_g: 10, carbs_g: 50, fat_g: 10, price_per_kg: 2500, tags: ['salt_high'] },
      { name: 'Lemon', grams: 30, qty: '1', optional: true },
      { name: 'Cooking Oil', grams: 30, qty: '2 tbsp' },
      { name: 'Salt', grams: 8, qty: '1½ tsp' },
    ],
    steps: [
      'Cut chicken into pieces and make small cuts on each.',
      'Mix yogurt, ginger garlic paste, tikka masala, lemon and salt.',
      'Marinate the chicken for at least 2 hours.',
      'Grill or bake at high heat, brushing with oil, until charred at the edges.',
      'Give it a coal smoke (dhuni) for 2 minutes and serve with chutney.',
    ],
    substitutes: [{ ingredient: 'Tikka Masala', substitute: 'Red chilli + garam masala + a pinch of food colour', note: '' }],
  };
}

// Models tried in order. Each has its own free-tier quota, so when one is busy another
// usually answers. Models that do not exist (renamed by Google) are skipped automatically.
const MODELS = [
  Deno.env.get('GEMINI_MODEL') || 'gemini-flash-latest',
  'gemini-flash-lite-latest',
  'gemini-2.5-flash',
  'gemini-2.5-flash-lite',
  'gemini-2.0-flash',
].filter((m, i, all) => all.indexOf(m) === i);

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

class FatalError extends Error {}

/** Ask Gemini, retrying and shifting models until one returns valid JSON. */
async function askGemini(key: string, body: string): Promise<Record<string, unknown>> {
  const deadline = Date.now() + 110_000; // stay under Supabase's 150 s limit
  let models = [...MODELS];
  let lastError = '';
  for (let attempt = 0; models.length > 0 && Date.now() < deadline; attempt++) {
    const model = models[attempt % models.length];
    try {
      const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
        body,
        signal: AbortSignal.timeout(Math.max(5_000, Math.min(50_000, deadline - Date.now()))),
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        const msg: string = data?.error?.message || `Gemini error ${res.status}`;
        lastError = `${model}: ${msg}`;
        if (/api key|api_key|permission|billing/i.test(msg) && (res.status === 400 || res.status === 401 || res.status === 403)) {
          throw new FatalError(msg); // a wrong key will not fix itself
        }
        if (res.status === 404 || (res.status === 400 && /not found|not supported/i.test(msg))) {
          models = models.filter((m) => m !== model); // this model does not exist for this key
          attempt--;
          continue;
        }
        // 429 / 500 / 503 / 504: busy, wait a little and try the next model
      } else {
        const text: string = (data?.candidates?.[0]?.content?.parts ?? []).map((p: { text?: string }) => p.text ?? '').join('');
        const cleaned = text.replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
        try {
          return JSON.parse(cleaned);
        } catch {
          lastError = `${model}: answer was not valid JSON`;
        }
      }
    } catch (e) {
      if (e instanceof FatalError) throw e;
      lastError = `${model}: ${e instanceof Error ? e.message : String(e)}`;
    }
    console.log(`attempt ${attempt + 1} failed → ${lastError}`);
    await sleep(Math.min(1000 * 2 ** Math.floor(attempt / Math.max(models.length, 1)), 6000));
  }
  console.log('all attempts failed', lastError);
  throw new Error('The AI is very busy right now. Please wait a minute and try again.');
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });

  try {
    const { mode, image_base64, mime_type } = await req.json();
    if (mode !== 'dish' && mode !== 'ingredients') return json({ error: 'mode must be "dish" or "ingredients"' }, 400);

    const key = Deno.env.get('GEMINI_API_KEY');
    if (!key) return json(demo(mode));
    if (!image_base64) return json({ error: 'image_base64 is required' }, 400);

    const body = JSON.stringify({
      contents: [
        {
          parts: [
            { inline_data: { mime_type: mime_type || 'image/jpeg', data: image_base64 } },
            { text: mode === 'dish' ? DISH_PROMPT : INGREDIENTS_PROMPT },
          ],
        },
      ],
      generationConfig: { responseMimeType: 'application/json', temperature: 0.2 },
    });
    const result = await askGemini(key, body);
    return json({ demo: false, ...result });
  } catch (e) {
    return json({ error: e instanceof Error ? e.message : String(e) }, 500);
  }
});
