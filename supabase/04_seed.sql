-- =====================================================================
-- ZAIQA · 04 · SEED DATA
-- Nutrition per 100 g (approx., USDA / common Pakistani values);
-- prices in PKR per kg (approx. Lahore/Karachi retail, late 2026).
-- Dishes go in through insert_dish(): the SAME function AI scans use.
-- =====================================================================

insert into public.categories (name, emoji, color) values
  ('Salan',        '🍛', 'peach'),
  ('Chawal',       '🍚', 'yellow'),
  ('Daal & Sabzi', '🥬', 'green'),
  ('Nashta',       '🍳', 'blue'),
  ('Chaat',        '🥗', 'pink'),
  ('Meetha',       '🍮', 'purple');

insert into public.nutrient_tags (code, label) values
  ('sugar',        'Added sugar'),
  ('refined_carb', 'Refined carbs'),
  ('starchy',      'Starchy'),
  ('high_fat',     'High in fat / ghee'),
  ('salt_high',    'Very salty'),
  ('red_meat',     'Red meat'),
  ('dairy',        'Dairy'),
  ('gluten',       'Gluten'),
  ('egg',          'Egg'),
  ('peanut',       'Peanut'),
  ('tree_nut',     'Tree nuts'),
  ('seafood',      'Fish / seafood');

insert into public.health_conditions (name, kind) values
  ('Diabetes', 'condition'), ('High BP', 'condition'), ('Cholesterol', 'condition'), ('Weight loss', 'condition'),
  ('Peanuts', 'allergy'), ('Dairy', 'allergy'), ('Gluten', 'allergy'), ('Eggs', 'allergy'),
  ('Seafood', 'allergy'), ('Tree nuts', 'allergy');

insert into public.condition_rules (condition_id, tag_id, severity, message)
select h.id, t.id, v.severity, v.message
from (values
  ('Diabetes',    'sugar',        'avoid',   'a lot of sugar'),
  ('Diabetes',    'refined_carb', 'careful', 'refined carbs raise blood sugar quickly'),
  ('Diabetes',    'starchy',      'careful', 'starchy, keep the portion small'),
  ('High BP',     'salt_high',    'avoid',   'very salty'),
  ('High BP',     'high_fat',     'careful', 'a lot of ghee / oil'),
  ('High BP',     'red_meat',     'careful', 'red meat, have a small portion'),
  ('Cholesterol', 'high_fat',     'avoid',   'high in saturated fat (ghee / butter / oil)'),
  ('Cholesterol', 'red_meat',     'careful', 'red meat raises cholesterol'),
  ('Cholesterol', 'egg',          'careful', 'egg yolks contain cholesterol'),
  ('Weight loss', 'high_fat',     'careful', 'calorie-dense fat'),
  ('Weight loss', 'sugar',        'careful', 'sugar adds empty calories'),
  ('Weight loss', 'refined_carb', 'careful', 'refined carbs, keep it small'),
  ('Peanuts',     'peanut',       'avoid',   'contains peanuts'),
  ('Dairy',       'dairy',        'avoid',   'contains dairy'),
  ('Gluten',      'gluten',       'avoid',   'contains gluten'),
  ('Eggs',        'egg',          'avoid',   'contains egg'),
  ('Seafood',     'seafood',      'avoid',   'contains fish'),
  ('Tree nuts',   'tree_nut',     'avoid',   'contains nuts')
) v(cond, tag, severity, message)
join public.health_conditions h on h.name = v.cond
join public.nutrient_tags t     on t.code = v.tag;

-- ---------------------------------------------------------------------
-- Ingredients  (name, kcal, protein, carbs, fat per 100 g, PKR/kg, staple?)
-- ---------------------------------------------------------------------
insert into public.ingredients (name, kcal_per_100g, protein_g, carbs_g, fat_g, price_per_kg, is_staple) values
  -- staples: assumed to be in every Pakistani kitchen (ginger, garlic and green chilli are marked below)
  ('Salt',                0,   0,    0,    0,    60,  true),
  ('Water',               0,   0,    0,    0,     0,  true),
  ('Cooking Oil',       884,   0,    0,  100,   620,  true),
  ('Red Chilli Powder', 282,  12,   50,   14,  1600,  true),
  ('Turmeric',          312,  10,   67,    3,  1200,  true),
  ('Coriander Powder',  298,  12,   55,   18,   900,  true),
  ('Cumin Seeds',       375,  18,   44,   22,  2400,  true),
  ('Garam Masala',      379,  15,   50,   15,  3000,  true),
  ('Black Pepper',      251,  10,   64,    3,  3200,  true),
  ('Chaat Masala',      200,   5,   40,    2,  1500,  true),
  ('Whole Spices',      350,  10,   60,   10,  4000,  true),
  -- protein
  ('Chicken',           165,  20,    0,    9,   760, false),
  ('Mutton',            294,  25,    0,   21,  2600, false),
  ('Beef',              250,  26,    0,   15,  1500, false),
  ('Beef Mince',        254,  17,    0,   20,  1400, false),
  ('Fish',              120,  20,    0,    4,  1300, false),
  ('Egg',               155,  13,  1.1,   11,   450, false),
  -- vegetables & herbs
  ('Onion',              40, 1.1,  9.3,  0.1,   120, false),
  ('Tomato',             18, 0.9,  3.9,  0.2,   140, false),
  ('Potato',             77,   2,   17,  0.1,    90, false),
  ('Garlic',            149, 6.4,   33,  0.5,   600, true),
  ('Ginger',             80, 1.8,   18,  0.8,   700, true),
  ('Ginger Garlic Paste',110,  3,   23,  0.6,   700, true),
  ('Green Chilli',       40,   2,  9.5,  0.2,   300, true),
  ('Fresh Coriander',    23, 2.1,  3.7,  0.5,   400, false),
  ('Mint',               70, 3.8,   15,  0.9,   400, false),
  ('Lemon',              29, 1.1,  9.3,  0.3,   400, false),
  ('Spinach',            23, 2.9,  3.6,  0.4,   150, false),
  ('Mustard Greens',     27, 2.9,  4.7,  0.4,   150, false),
  ('Okra',               33, 1.9,    7,  0.2,   260, false),
  ('Cauliflower',        25, 1.9,    5,  0.3,   150, false),
  ('Peas',               81, 5.4,   14,  0.4,   320, false),
  ('Carrot',             41, 0.9,   10,  0.2,   120, false),
  ('Capsicum',           20, 0.9,  4.6,  0.2,   350, false),
  ('Cucumber',           15, 0.7,  3.6,  0.1,   120, false),
  -- dairy & fats
  ('Yogurt',             61, 3.5,  4.7,  3.3,   320, false),
  ('Milk',               61, 3.2,  4.8,  3.3,   220, false),
  ('Ghee',              900,   0,    0,  100,  2000, false),
  ('Butter',            717, 0.9,  0.1,   81,  2600, false),
  ('Cream',             340, 2.1,  2.8,   36,  1300, false),
  -- grains, flours, pulses
  ('Basmati Rice',      360,   7,   80,  0.6,   380, false),
  ('Wheat Flour',       340,  13,   72,  2.5,   140, false),
  ('Maida',             364,  10,   76,    1,   170, false),
  ('Besan',             387,  22,   58,  6.7,   320, false),
  ('Semolina',          360,  13,   73,    1,   220, false),
  ('Vermicelli',        350,  12,   75,  1.5,   450, false),
  ('Makki Atta',        365,   9,   74,    4,   180, false),
  ('Cornflour',         381, 0.3,   91,  0.1,   400, false),
  ('Bread',             265,   9,   49,  3.2,   320, false),
  ('Masoor Daal',       352,  25,   63,    1,   320, false),
  ('Moong Daal',        347,  24,   63,  1.2,   380, false),
  ('Chana Daal',        360,  22,   60,    5,   300, false),
  ('White Chickpeas',   164, 8.9,   27,  2.6,   380, false),
  ('Black Chickpeas',   164, 8.9,   27,  2.6,   300, false),
  -- others
  ('Sugar',             387,   0,  100,    0,   170, false),
  ('Peanuts',           567,  26,   16,   49,   900, false),
  ('Almonds',           579,  21,   22,   50,  3200, false),
  ('Tamarind',          239, 2.8,   62,  0.6,   500, false),
  ('Soy Sauce',          53,   8,  4.9,  0.6,   900, false),
  ('Biryani Masala',    300,  10,   50,   10,  2500, false),
  ('Nihari Masala',     300,  10,   50,   10,  2500, false);

insert into public.ingredient_tags (ingredient_id, tag_id)
select i.id, t.id
from (values
  ('Sugar','sugar'),
  ('Maida','refined_carb'), ('Basmati Rice','refined_carb'), ('Bread','refined_carb'),
  ('Semolina','refined_carb'), ('Vermicelli','refined_carb'), ('Cornflour','refined_carb'),
  ('Potato','starchy'), ('Basmati Rice','starchy'), ('Makki Atta','starchy'),
  ('Ghee','high_fat'), ('Butter','high_fat'), ('Cream','high_fat'), ('Cooking Oil','high_fat'),
  ('Soy Sauce','salt_high'), ('Biryani Masala','salt_high'), ('Nihari Masala','salt_high'),
  ('Mutton','red_meat'), ('Beef','red_meat'), ('Beef Mince','red_meat'),
  ('Yogurt','dairy'), ('Milk','dairy'), ('Ghee','dairy'), ('Butter','dairy'), ('Cream','dairy'),
  ('Wheat Flour','gluten'), ('Maida','gluten'), ('Semolina','gluten'), ('Vermicelli','gluten'), ('Bread','gluten'),
  ('Egg','egg'), ('Peanuts','peanut'), ('Almonds','tree_nut'), ('Fish','seafood')
) v(ing, tag)
join public.ingredients i   on lower(i.name) = lower(v.ing)
join public.nutrient_tags t on t.code = v.tag;

-- Roman Urdu / English alternatives so the AI's words map to one ingredient
insert into public.ingredient_aliases (alias, ingredient_id)
select lower(v.alias), i.id
from (values
  ('namak','Salt'), ('pani','Water'),
  ('tel','Cooking Oil'), ('oil','Cooking Oil'), ('vegetable oil','Cooking Oil'), ('canola oil','Cooking Oil'),
  ('lal mirch','Red Chilli Powder'), ('red chilli','Red Chilli Powder'), ('chili powder','Red Chilli Powder'), ('red chili powder','Red Chilli Powder'),
  ('haldi','Turmeric'), ('turmeric powder','Turmeric'),
  ('dhania powder','Coriander Powder'),
  ('zeera','Cumin Seeds'), ('jeera','Cumin Seeds'), ('cumin','Cumin Seeds'),
  ('kali mirch','Black Pepper'), ('pepper','Black Pepper'),
  ('sabut garam masala','Whole Spices'), ('cardamom','Whole Spices'), ('elaichi','Whole Spices'), ('cloves','Whole Spices'), ('bay leaf','Whole Spices'), ('cinnamon','Whole Spices'),
  ('murgh','Chicken'), ('murghi','Chicken'), ('chicken breast','Chicken'), ('boneless chicken','Chicken'),
  ('gosht','Mutton'), ('bakra','Mutton'), ('lamb','Mutton'), ('goat meat','Mutton'),
  ('gaye ka gosht','Beef'), ('bade ka gosht','Beef'),
  ('qeema','Beef Mince'), ('keema','Beef Mince'), ('mince','Beef Mince'), ('minced meat','Beef Mince'), ('ground beef','Beef Mince'),
  ('machli','Fish'), ('machhli','Fish'),
  ('anda','Egg'), ('anday','Egg'), ('eggs','Egg'),
  ('pyaz','Onion'), ('piyaz','Onion'), ('onions','Onion'),
  ('tamatar','Tomato'), ('tomatoes','Tomato'),
  ('aloo','Potato'), ('potatoes','Potato'),
  ('lehsan','Garlic'), ('lahsan','Garlic'), ('garlic cloves','Garlic'),
  ('adrak','Ginger'),
  ('adrak lehsan paste','Ginger Garlic Paste'),
  ('hari mirch','Green Chilli'), ('green chillies','Green Chilli'), ('green chili','Green Chilli'), ('green chilies','Green Chilli'),
  ('hara dhania','Fresh Coriander'), ('dhania','Fresh Coriander'), ('cilantro','Fresh Coriander'), ('coriander','Fresh Coriander'), ('coriander leaves','Fresh Coriander'),
  ('podina','Mint'), ('pudina','Mint'), ('mint leaves','Mint'),
  ('nimbu','Lemon'), ('lime','Lemon'), ('lemon juice','Lemon'),
  ('palak','Spinach'),
  ('sarson','Mustard Greens'), ('sarson ka saag','Mustard Greens'),
  ('bhindi','Okra'), ('lady finger','Okra'), ('ladyfinger','Okra'),
  ('gobhi','Cauliflower'), ('phool gobhi','Cauliflower'),
  ('matar','Peas'), ('green peas','Peas'),
  ('gajar','Carrot'),
  ('shimla mirch','Capsicum'), ('bell pepper','Capsicum'), ('green pepper','Capsicum'),
  ('kheera','Cucumber'),
  ('dahi','Yogurt'), ('curd','Yogurt'), ('yoghurt','Yogurt'),
  ('doodh','Milk'),
  ('desi ghee','Ghee'), ('clarified butter','Ghee'),
  ('makhan','Butter'),
  ('malai','Cream'),
  ('chawal','Basmati Rice'), ('rice','Basmati Rice'), ('basmati','Basmati Rice'),
  ('atta','Wheat Flour'), ('whole wheat flour','Wheat Flour'), ('flour','Wheat Flour'),
  ('all purpose flour','Maida'), ('plain flour','Maida'), ('refined flour','Maida'),
  ('gram flour','Besan'), ('chickpea flour','Besan'),
  ('suji','Semolina'), ('sooji','Semolina'),
  ('seviyan','Vermicelli'), ('sewaiyan','Vermicelli'),
  ('makki ka atta','Makki Atta'), ('maize flour','Makki Atta'), ('cornmeal','Makki Atta'),
  ('corn starch','Cornflour'), ('cornstarch','Cornflour'),
  ('double roti','Bread'),
  ('cheeni','Sugar'), ('chini','Sugar'),
  ('masoor','Masoor Daal'), ('masoor ki daal','Masoor Daal'), ('red lentils','Masoor Daal'),
  ('moong','Moong Daal'), ('moong ki daal','Moong Daal'), ('yellow lentils','Moong Daal'),
  ('chanay ki daal','Chana Daal'), ('split chickpeas','Chana Daal'),
  ('chickpeas','White Chickpeas'), ('chickpea','White Chickpeas'), ('safaid chanay','White Chickpeas'), ('kabuli chana','White Chickpeas'), ('chole','White Chickpeas'),
  ('kala chana','Black Chickpeas'), ('kalay chanay','Black Chickpeas'),
  ('moongphali','Peanuts'), ('peanut','Peanuts'),
  ('badam','Almonds'), ('almond','Almonds'),
  ('imli','Tamarind'), ('imli chutney','Tamarind')
) v(alias, ing)
join public.ingredients i on lower(i.name) = lower(v.ing)
on conflict (alias) do nothing;

insert into public.substitutes (ingredient_id, substitute, note)
select i.id, v.sub, v.note
from (values
  ('Yogurt',              '1 cup milk + 1 tbsp lemon juice', 'Rest it for 10 minutes'),
  ('Yogurt',              '2 tomatoes, extra',                'For tang in a salan'),
  ('Maida',               'Wheat Flour (atta)',               'Slightly denser, more fibre'),
  ('Ghee',                'Cooking Oil',                      'Lighter, less saturated fat'),
  ('Butter',              'Ghee or Cooking Oil',              null),
  ('Cream',               'Milk + 1 tsp cornflour',           'Simmer until thick'),
  ('Tamarind',            'Lemon juice + a pinch of sugar',   null),
  ('Lemon',               'Vinegar or a spoon of yogurt',     'For sourness'),
  ('Tomato',              'Tomato paste',                     '1 tbsp for each tomato'),
  ('Ginger Garlic Paste', 'Fresh ginger and garlic, crushed', null),
  ('Sugar',               'Gur (jaggery)',                    'Still sugar, use a little less'),
  ('Basmati Rice',        'Any long-grain rice',              null),
  ('Fresh Coriander',     'Mint leaves',                      null),
  ('Masoor Daal',         'Moong Daal',                       'Cooks in the same time'),
  ('Besan',               'Cornflour',                        'For coating and frying'),
  ('Egg',                 '1 tbsp besan + 3 tbsp water',      'For binding'),
  ('Biryani Masala',      'Garam masala + red chilli + dried plum (aloo bukhara)', null),
  ('Nihari Masala',       'Garam masala + fennel + dry ginger powder', null),
  ('Green Chilli',        'Red Chilli Powder',                'Use half the amount'),
  ('Spinach',             'Mustard Greens or methi',          null),
  ('Chicken',             'White Chickpeas',                  'Vegetarian version'),
  ('Beef Mince',          'Chicken mince',                    'Leaner'),
  ('Peas',                'Diced carrots',                    null)
) v(ing, sub, note)
join public.ingredients i on lower(i.name) = lower(v.ing);

-- ---------------------------------------------------------------------
-- Dishes (grams are for the whole recipe; outside price = same amount bought outside)
-- ---------------------------------------------------------------------
select public.insert_dish($j${
 "name":"Chicken Karahi","urdu_name":"چکن کڑاہی","category":"Salan","meal_type":"Dinner","emoji":"🍗","color":"peach",
 "minutes":40,"serves":4,"outside_price_pkr":2800,
 "ingredients":[
  {"name":"Chicken","grams":1000,"qty":"1 kg"},{"name":"Tomato","grams":400,"qty":"4 medium"},
  {"name":"Cooking Oil","grams":60,"qty":"¼ cup"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":30,"qty":"6"},{"name":"Yogurt","grams":120,"qty":"½ cup"},
  {"name":"Ginger","grams":15,"qty":"1 inch"},{"name":"Fresh Coriander","grams":15,"qty":"a handful"},
  {"name":"Salt","grams":10,"qty":"2 tsp"},{"name":"Red Chilli Powder","grams":8,"qty":"2 tsp"},
  {"name":"Black Pepper","grams":3,"qty":"1 tsp, crushed"},{"name":"Garam Masala","grams":3,"qty":"½ tsp"}],
 "steps":["Heat oil in a karahi and fry the chicken on high flame for 5–7 minutes.",
  "Add ginger garlic paste and salt, cook for 2 minutes.",
  "Add chopped tomatoes, cover and cook until soft (about 10 minutes).",
  "Mash the tomatoes, add yogurt and spices, and bhuno until the oil separates.",
  "Finish with green chillies, ginger julienne, black pepper and fresh coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chicken Biryani","urdu_name":"چکن بریانی","category":"Chawal","meal_type":"Dinner","emoji":"🍛","color":"yellow",
 "minutes":75,"serves":8,"outside_price_pkr":3600,
 "ingredients":[
  {"name":"Basmati Rice","grams":750,"qty":"3½ cups"},{"name":"Chicken","grams":1000,"qty":"1 kg"},
  {"name":"Onion","grams":300,"qty":"3 large"},{"name":"Yogurt","grams":250,"qty":"1 cup"},
  {"name":"Tomato","grams":200,"qty":"2"},{"name":"Cooking Oil","grams":120,"qty":"½ cup"},
  {"name":"Biryani Masala","grams":50,"qty":"1 packet"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":20,"qty":"4"},{"name":"Mint","grams":15,"qty":"a handful"},
  {"name":"Fresh Coriander","grams":10,"qty":"a few sprigs"},{"name":"Lemon","grams":30,"qty":"1"},
  {"name":"Salt","grams":15,"qty":"1 tbsp"},{"name":"Whole Spices","grams":5,"qty":"bay leaf, cloves, cardamom"}],
 "steps":["Fry sliced onions until golden; take half out for layering.",
  "Add chicken, ginger garlic paste, tomatoes, yogurt and biryani masala; cook until the chicken is tender.",
  "Boil rice with whole spices and salt until 70% done, then drain.",
  "Layer rice over the chicken with mint, coriander, green chillies, lemon and fried onions.",
  "Cover tightly and dum on a very low flame for 15–20 minutes."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Daal Chawal","urdu_name":"دال چاول","category":"Chawal","meal_type":"Lunch","emoji":"🍚","color":"green",
 "minutes":40,"serves":4,"outside_price_pkr":1000,
 "ingredients":[
  {"name":"Masoor Daal","grams":200,"qty":"1 cup"},{"name":"Basmati Rice","grams":300,"qty":"1½ cups"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Garlic","grams":15,"qty":"4 cloves"},
  {"name":"Tomato","grams":100,"qty":"1"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Cooking Oil","grams":30,"qty":"2 tbsp"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":3,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Wash and soak the daal for 20 minutes, then boil with turmeric, salt and tomato until soft.",
  "Cook the rice separately until fluffy.",
  "Make a tarka: fry garlic, cumin and onion in oil until golden.",
  "Pour the tarka over the daal, add green chillies and serve with rice."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Paratha","urdu_name":"آلو پراٹھا","category":"Nashta","meal_type":"Breakfast","emoji":"🫓","color":"purple",
 "minutes":35,"serves":4,"outside_price_pkr":600,
 "ingredients":[
  {"name":"Wheat Flour","grams":300,"qty":"2 cups"},{"name":"Potato","grams":400,"qty":"4 medium"},
  {"name":"Ghee","grams":60,"qty":"4 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"2 tbsp, chopped"},{"name":"Red Chilli Powder","grams":3,"qty":"1 tsp"},
  {"name":"Cumin Seeds","grams":2,"qty":"½ tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Knead a soft dough and rest it for 15 minutes.",
  "Mash boiled potatoes with chillies, coriander, cumin and salt.",
  "Stuff a ball of dough with the filling and roll it out gently.",
  "Cook on a hot tawa, flipping and brushing each side with ghee until golden."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Halwa Puri","urdu_name":"حلوہ پوری","category":"Nashta","meal_type":"Breakfast","emoji":"🥘","color":"pink",
 "minutes":60,"serves":4,"outside_price_pkr":1200,
 "ingredients":[
  {"name":"Maida","grams":300,"qty":"2 cups"},{"name":"Semolina","grams":150,"qty":"1 cup"},
  {"name":"Sugar","grams":150,"qty":"¾ cup"},{"name":"Ghee","grams":120,"qty":"½ cup"},
  {"name":"Cooking Oil","grams":100,"qty":"for frying (absorbed)"},{"name":"White Chickpeas","grams":300,"qty":"1½ cups, boiled"},
  {"name":"Onion","grams":80,"qty":"1 small"},{"name":"Tomato","grams":100,"qty":"1"},
  {"name":"Almonds","grams":15,"qty":"10, sliced"},{"name":"Whole Spices","grams":3,"qty":"cardamom"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Halwa: roast semolina in ghee with cardamom until golden, add sugar syrup and cook until thick; top with almonds.",
  "Chanay: fry onion and tomato with spices, add boiled chickpeas and simmer for 10 minutes.",
  "Puri: knead maida with a little oil and water, roll small rounds.",
  "Deep fry the puris in hot oil until they puff up. Serve together."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chana Chaat","urdu_name":"چنا چاٹ","category":"Chaat","meal_type":"Snack","emoji":"🥗","color":"green",
 "minutes":15,"serves":3,"outside_price_pkr":600,
 "ingredients":[
  {"name":"White Chickpeas","grams":400,"qty":"2 cups, boiled"},{"name":"Onion","grams":80,"qty":"1 small"},
  {"name":"Tomato","grams":100,"qty":"1"},{"name":"Cucumber","grams":80,"qty":"1 small"},
  {"name":"Tamarind","grams":30,"qty":"3 tbsp chutney"},{"name":"Lemon","grams":20,"qty":"½"},
  {"name":"Green Chilli","grams":5,"qty":"1"},{"name":"Fresh Coriander","grams":10,"qty":"a handful"},
  {"name":"Chaat Masala","grams":5,"qty":"1 tsp"},{"name":"Salt","grams":3,"qty":"½ tsp"}],
 "steps":["Chop onion, tomato, cucumber and green chilli finely.",
  "Mix with the chickpeas, chaat masala and salt.",
  "Add imli chutney and lemon juice, garnish with coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Anday","urdu_name":"آلو انڈے","category":"Salan","meal_type":"Lunch","emoji":"🥚","color":"yellow",
 "minutes":30,"serves":4,"outside_price_pkr":900,
 "ingredients":[
  {"name":"Egg","grams":300,"qty":"6 eggs, boiled"},{"name":"Potato","grams":400,"qty":"3 medium"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"for garnish"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Fry onion until golden, add ginger garlic paste and tomatoes with spices.",
  "Bhuno the masala until the oil separates.",
  "Add cubed potatoes and a cup of water, cover and cook until tender.",
  "Add the boiled eggs (lightly scored), simmer 5 minutes and garnish."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Desi Omelette","urdu_name":"دیسی آملیٹ","category":"Nashta","meal_type":"Breakfast","emoji":"🍳","color":"blue",
 "minutes":10,"serves":2,"outside_price_pkr":400,
 "ingredients":[
  {"name":"Egg","grams":150,"qty":"3 eggs"},{"name":"Onion","grams":50,"qty":"½"},
  {"name":"Tomato","grams":50,"qty":"½"},{"name":"Green Chilli","grams":5,"qty":"1"},
  {"name":"Fresh Coriander","grams":5,"qty":"1 tbsp"},{"name":"Cooking Oil","grams":15,"qty":"1 tbsp"},
  {"name":"Red Chilli Powder","grams":1,"qty":"a pinch"},{"name":"Salt","grams":2,"qty":"a pinch"}],
 "steps":["Beat the eggs with chopped onion, tomato, chilli, coriander and spices.",
  "Heat oil in a pan and pour in the mixture.",
  "Cook on medium flame, flip once and serve with paratha or bread."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Sarson Ka Saag","urdu_name":"سرسوں کا ساگ","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🥬","color":"green",
 "minutes":90,"serves":4,"outside_price_pkr":1100,
 "ingredients":[
  {"name":"Mustard Greens","grams":1000,"qty":"1 kg"},{"name":"Spinach","grams":300,"qty":"1 bunch"},
  {"name":"Makki Atta","grams":40,"qty":"3 tbsp"},{"name":"Garlic","grams":20,"qty":"6 cloves"},
  {"name":"Ginger","grams":15,"qty":"1 inch"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Ghee","grams":50,"qty":"3 tbsp"},
  {"name":"Butter","grams":30,"qty":"for topping"},{"name":"Salt","grams":10,"qty":"2 tsp"}],
 "steps":["Wash and chop the greens; boil with ginger, garlic, chillies and salt until very soft.",
  "Blend or ghotna roughly, then stir in makki atta and cook for 15 minutes.",
  "Fry onion in ghee until golden and pour over the saag.",
  "Serve with a cube of butter and makki ki roti."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Bhindi Masala","urdu_name":"بھنڈی مسالہ","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🫑","color":"green",
 "minutes":30,"serves":3,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Okra","grams":500,"qty":"500 g"},{"name":"Onion","grams":150,"qty":"1 large"},
  {"name":"Tomato","grams":150,"qty":"2 small"},{"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Lemon","grams":10,"qty":"a squeeze"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Coriander Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Wash and fully dry the okra, then cut into pieces.",
  "Fry okra in oil until it is no longer sticky; set aside.",
  "Fry onion, add tomatoes and spices, cook into a thick masala.",
  "Add the okra back, toss for 5 minutes and finish with lemon."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Gobhi","urdu_name":"آلو گوبھی","category":"Daal & Sabzi","meal_type":"Dinner","emoji":"🥦","color":"blue",
 "minutes":35,"serves":4,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Cauliflower","grams":600,"qty":"1 medium head"},{"name":"Potato","grams":300,"qty":"2 large"},
  {"name":"Onion","grams":100,"qty":"1"},{"name":"Tomato","grams":150,"qty":"2 small"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"for garnish"},
  {"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},{"name":"Turmeric","grams":2,"qty":"½ tsp"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Splutter cumin in hot oil, add onion and ginger garlic paste.",
  "Add tomatoes and spices, cook until soft.",
  "Add potato and cauliflower, cover and cook on low flame for 15–20 minutes.",
  "Garnish with coriander and green chillies."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Yakhni Pulao","urdu_name":"یخنی پلاؤ","category":"Chawal","meal_type":"Lunch","emoji":"🍲","color":"yellow",
 "minutes":70,"serves":6,"outside_price_pkr":2400,
 "ingredients":[
  {"name":"Basmati Rice","grams":600,"qty":"3 cups"},{"name":"Chicken","grams":800,"qty":"800 g"},
  {"name":"Onion","grams":200,"qty":"2"},{"name":"Yogurt","grams":120,"qty":"½ cup"},
  {"name":"Cooking Oil","grams":90,"qty":"6 tbsp"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Green Chilli","grams":15,"qty":"3"},{"name":"Whole Spices","grams":10,"qty":"sabut garam masala"},
  {"name":"Salt","grams":14,"qty":"1 tbsp"}],
 "steps":["Boil chicken with whole spices, ginger and garlic to make yakhni (stock).",
  "Fry onion golden in oil, add chicken and yogurt and bhuno.",
  "Add soaked rice and measured yakhni, bring to a boil.",
  "When water dries, cover and dum on low flame for 15 minutes."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Beef Nihari","urdu_name":"بیف نہاری","category":"Salan","meal_type":"Breakfast","emoji":"🍲","color":"peach",
 "minutes":240,"serves":6,"outside_price_pkr":3000,
 "ingredients":[
  {"name":"Beef","grams":1000,"qty":"1 kg (shank)"},{"name":"Nihari Masala","grams":50,"qty":"1 packet"},
  {"name":"Ghee","grams":120,"qty":"½ cup"},{"name":"Wheat Flour","grams":60,"qty":"½ cup"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Ginger","grams":30,"qty":"for garnish"},
  {"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Lemon","grams":30,"qty":"1"},{"name":"Fresh Coriander","grams":15,"qty":"a handful"},
  {"name":"Salt","grams":10,"qty":"2 tsp"}],
 "steps":["Fry onion in ghee, add beef, ginger garlic paste and nihari masala.",
  "Add water and slow cook for 3–4 hours until the meat is very tender.",
  "Mix flour in water and stir in to thicken the gravy; cook 20 more minutes.",
  "Serve with ginger, green chillies, coriander and lemon."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Lahori Fried Fish","urdu_name":"لاہوری فرائی مچھلی","category":"Chaat","meal_type":"Dinner","emoji":"🐟","color":"blue",
 "minutes":30,"serves":4,"outside_price_pkr":2400,
 "ingredients":[
  {"name":"Fish","grams":800,"qty":"800 g"},{"name":"Besan","grams":100,"qty":"¾ cup"},
  {"name":"Egg","grams":50,"qty":"1"},{"name":"Ginger Garlic Paste","grams":30,"qty":"2 tbsp"},
  {"name":"Lemon","grams":30,"qty":"1"},{"name":"Cooking Oil","grams":80,"qty":"for frying (absorbed)"},
  {"name":"Red Chilli Powder","grams":8,"qty":"2 tsp"},{"name":"Chaat Masala","grams":5,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Marinate fish with lemon, ginger garlic paste and salt for 20 minutes.",
  "Make a thick batter of besan, egg, chilli and a little water.",
  "Coat the fish and deep fry until crisp and golden.",
  "Sprinkle chaat masala and serve with lemon and chutney."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Keema Matar","urdu_name":"قیمہ مٹر","category":"Salan","meal_type":"Dinner","emoji":"🍛","color":"peach",
 "minutes":40,"serves":4,"outside_price_pkr":1600,
 "ingredients":[
  {"name":"Beef Mince","grams":500,"qty":"500 g"},{"name":"Peas","grams":250,"qty":"1½ cups"},
  {"name":"Onion","grams":150,"qty":"1 large"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Yogurt","grams":60,"qty":"¼ cup"},{"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},
  {"name":"Ginger Garlic Paste","grams":20,"qty":"1 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"for garnish"},{"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Garam Masala","grams":3,"qty":"½ tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Fry onion, add mince and ginger garlic paste and cook until it changes colour.",
  "Add tomatoes, yogurt and spices, bhuno until the oil separates.",
  "Add peas with a little water, cover and cook for 10 minutes.",
  "Finish with garam masala, green chillies and coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chana Daal","urdu_name":"چنے کی دال","category":"Daal & Sabzi","meal_type":"Lunch","emoji":"🥘","color":"yellow",
 "minutes":50,"serves":4,"outside_price_pkr":800,
 "ingredients":[
  {"name":"Chana Daal","grams":250,"qty":"1¼ cups"},{"name":"Onion","grams":100,"qty":"1"},
  {"name":"Tomato","grams":150,"qty":"2 small"},{"name":"Ginger Garlic Paste","grams":15,"qty":"1 tbsp"},
  {"name":"Cooking Oil","grams":40,"qty":"3 tbsp"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"for garnish"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Turmeric","grams":2,"qty":"½ tsp"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":8,"qty":"1½ tsp"}],
 "steps":["Soak chana daal for 1 hour, then boil with turmeric until soft but whole.",
  "Fry onion, ginger garlic paste and tomatoes with spices.",
  "Add the daal and simmer for 10 minutes.",
  "Top with a cumin tarka, green chillies and coriander."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Kheer","urdu_name":"کھیر","category":"Meetha","meal_type":"Dessert","emoji":"🍮","color":"purple",
 "minutes":60,"serves":6,"outside_price_pkr":900,
 "ingredients":[
  {"name":"Milk","grams":1500,"qty":"1.5 litre"},{"name":"Basmati Rice","grams":100,"qty":"½ cup"},
  {"name":"Sugar","grams":150,"qty":"¾ cup"},{"name":"Almonds","grams":30,"qty":"a handful"},
  {"name":"Whole Spices","grams":3,"qty":"4 cardamom pods"}],
 "steps":["Soak rice for 30 minutes and crush it lightly.",
  "Boil milk, add rice and cardamom, cook on low flame stirring often.",
  "When thick and creamy (about 45 minutes), add sugar and cook 5 more minutes.",
  "Garnish with almonds and serve chilled."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Sheer Khurma","urdu_name":"شیر خرمہ","category":"Meetha","meal_type":"Dessert","emoji":"🍜","color":"pink",
 "minutes":25,"serves":4,"outside_price_pkr":700,
 "ingredients":[
  {"name":"Milk","grams":1000,"qty":"1 litre"},{"name":"Vermicelli","grams":100,"qty":"1 cup"},
  {"name":"Sugar","grams":100,"qty":"½ cup"},{"name":"Ghee","grams":30,"qty":"2 tbsp"},
  {"name":"Almonds","grams":20,"qty":"10, sliced"},{"name":"Whole Spices","grams":2,"qty":"cardamom"}],
 "steps":["Roast vermicelli in ghee until golden.",
  "Add milk and cardamom and bring to a boil.",
  "Simmer for 10 minutes, add sugar and nuts.",
  "Serve warm or chilled."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Chicken Jalfrezi","urdu_name":"چکن جلفریزی","category":"Salan","meal_type":"Dinner","emoji":"🌶️","color":"pink",
 "minutes":35,"serves":4,"outside_price_pkr":2000,
 "ingredients":[
  {"name":"Chicken","grams":700,"qty":"700 g boneless"},{"name":"Capsicum","grams":200,"qty":"2"},
  {"name":"Onion","grams":200,"qty":"2"},{"name":"Tomato","grams":200,"qty":"2"},
  {"name":"Cooking Oil","grams":45,"qty":"3 tbsp"},{"name":"Ginger Garlic Paste","grams":20,"qty":"1 tbsp"},
  {"name":"Soy Sauce","grams":15,"qty":"1 tbsp"},{"name":"Green Chilli","grams":15,"qty":"3"},
  {"name":"Red Chilli Powder","grams":5,"qty":"1 tsp"},{"name":"Turmeric","grams":2,"qty":"½ tsp"},
  {"name":"Garam Masala","grams":3,"qty":"½ tsp"},{"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Fry chicken strips with ginger garlic paste until white.",
  "Add tomatoes, soy sauce and spices; cook until thick.",
  "Add cubed onion, capsicum and green chillies; stir fry 3–4 minutes so they stay crunchy.",
  "Sprinkle garam masala and serve."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Egg Fried Rice","urdu_name":"ایگ فرائیڈ رائس","category":"Chawal","meal_type":"Dinner","emoji":"🍳","color":"blue",
 "minutes":25,"serves":3,"outside_price_pkr":1100,
 "ingredients":[
  {"name":"Basmati Rice","grams":300,"qty":"1½ cups"},{"name":"Egg","grams":150,"qty":"3"},
  {"name":"Carrot","grams":80,"qty":"1"},{"name":"Peas","grams":80,"qty":"½ cup"},
  {"name":"Capsicum","grams":60,"qty":"½"},{"name":"Soy Sauce","grams":20,"qty":"1½ tbsp"},
  {"name":"Cooking Oil","grams":30,"qty":"2 tbsp"},{"name":"Garlic","grams":10,"qty":"3 cloves"},
  {"name":"Black Pepper","grams":2,"qty":"½ tsp"},{"name":"Salt","grams":4,"qty":"¾ tsp"}],
 "steps":["Boil rice and let it cool (leftover rice works best).",
  "Scramble the eggs in oil and set aside.",
  "Stir fry garlic, carrot, peas and capsicum on high flame.",
  "Add rice, eggs, soy sauce, pepper and salt; toss well."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Aloo Samosa","urdu_name":"آلو سموسہ","category":"Chaat","meal_type":"Snack","emoji":"🥟","color":"yellow",
 "minutes":60,"serves":6,"outside_price_pkr":600,
 "ingredients":[
  {"name":"Maida","grams":250,"qty":"2 cups"},{"name":"Potato","grams":400,"qty":"4 medium"},
  {"name":"Peas","grams":100,"qty":"½ cup"},{"name":"Onion","grams":60,"qty":"1 small"},
  {"name":"Cooking Oil","grams":150,"qty":"for dough + frying (absorbed)"},{"name":"Green Chilli","grams":10,"qty":"2"},
  {"name":"Fresh Coriander","grams":10,"qty":"2 tbsp"},{"name":"Cumin Seeds","grams":3,"qty":"1 tsp"},
  {"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},{"name":"Chaat Masala","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":6,"qty":"1 tsp"}],
 "steps":["Knead maida with oil and salt into a stiff dough; rest 20 minutes.",
  "Make the filling: mashed potato, peas, onion, chillies, coriander and spices.",
  "Roll, cut and fold into cones, fill and seal the edges.",
  "Deep fry on medium-low flame until crisp and golden (makes 12)."]
}$j$::jsonb, 'seed', null);

select public.insert_dish($j${
 "name":"Pakoray","urdu_name":"پکوڑے","category":"Chaat","meal_type":"Snack","emoji":"🧅","color":"peach",
 "minutes":30,"serves":4,"outside_price_pkr":500,
 "ingredients":[
  {"name":"Besan","grams":200,"qty":"1½ cups"},{"name":"Onion","grams":150,"qty":"2, sliced"},
  {"name":"Potato","grams":100,"qty":"1, thin slices"},{"name":"Spinach","grams":50,"qty":"a handful"},
  {"name":"Green Chilli","grams":10,"qty":"2"},{"name":"Fresh Coriander","grams":10,"qty":"2 tbsp"},
  {"name":"Cooking Oil","grams":100,"qty":"for frying (absorbed)"},{"name":"Red Chilli Powder","grams":4,"qty":"1 tsp"},
  {"name":"Salt","grams":5,"qty":"1 tsp"}],
 "steps":["Mix besan with spices and water into a thick batter.",
  "Add onion, potato, spinach, chillies and coriander.",
  "Drop spoonfuls into hot oil and fry until crisp.",
  "Serve hot with imli or mint chutney."]
}$j$::jsonb, 'seed', null);

-- Garnish is optional: it never makes a dish 'missing' an ingredient
update public.dish_ingredients di
   set is_optional = true
  from public.ingredients i
 where i.id = di.ingredient_id
   and (i.name in ('Fresh Coriander', 'Mint') or (i.name = 'Lemon' and di.grams <= 30));
