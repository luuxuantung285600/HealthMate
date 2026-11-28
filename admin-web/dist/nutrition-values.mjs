// Append-only order shared with historical eight-slot meal snapshots.
export const nutrientDefinitions = [
  {
    "key": "sugar",
    "label": "Đường",
    "unit": "g",
    "maximum": 2000
  },
  {
    "key": "saturatedFat",
    "label": "Béo bão hòa",
    "unit": "g",
    "maximum": 2000
  },
  {
    "key": "sodium",
    "label": "Natri",
    "unit": "mg",
    "maximum": 100000
  },
  {
    "key": "potassium",
    "label": "Kali",
    "unit": "mg",
    "maximum": 100000
  },
  {
    "key": "calcium",
    "label": "Canxi",
    "unit": "mg",
    "maximum": 100000
  },
  {
    "key": "iron",
    "label": "Sắt",
    "unit": "mg",
    "maximum": 10000
  },
  {
    "key": "vitaminC",
    "label": "Vitamin C",
    "unit": "mg",
    "maximum": 100000
  },
  {
    "key": "cholesterol",
    "label": "Cholesterol",
    "unit": "mg",
    "maximum": 100000
  },
  {
    "key": "vitaminA",
    "label": "Vitamin A (RAE)",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "vitaminARetinol",
    "label": "Vitamin A (retinol)",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB1",
    "label": "Vitamin B1",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB2",
    "label": "Vitamin B2",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB3",
    "label": "Vitamin B3 / PP (niacin)",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB5",
    "label": "Vitamin B5",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB6",
    "label": "Vitamin B6",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "folate",
    "label": "Vitamin B9 (folat tổng)",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "folicAcid",
    "label": "Axit folic",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "vitaminB12",
    "label": "Vitamin B12",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "vitaminD",
    "label": "Vitamin D (D2 + D3)",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "vitaminE",
    "label": "Vitamin E (alpha-tocopherol)",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "vitaminK",
    "label": "Vitamin K1",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "biotin",
    "label": "Vitamin B7 / H (biotin)",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "magnesium",
    "label": "Magie",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "phosphorus",
    "label": "Phốt pho",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "zinc",
    "label": "Kẽm",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "copper",
    "label": "Đồng",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "manganese",
    "label": "Mangan",
    "unit": "mg",
    "maximum": 1000000
  },
  {
    "key": "selenium",
    "label": "Selen",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "iodine",
    "label": "Iod",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "alphaCarotene",
    "label": "Alpha-caroten",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "betaCarotene",
    "label": "Beta-caroten",
    "unit": "mcg",
    "maximum": 1000000
  },
  {
    "key": "lycopene",
    "label": "Lycopen",
    "unit": "mcg",
    "maximum": 1000000
  }
];
export const extraNutrientFields = nutrientDefinitions.map(n=>n.key);
export function catalogExtras(row) {
  let raw=row.extraNutrientsPer100g;
  if(typeof raw==='string') {
    try {const values=JSON.parse(raw);raw=Array.isArray(values)&&[8,extraNutrientFields.length].includes(values.length)?Object.fromEntries(extraNutrientFields.slice(0,values.length).map((key,i)=>[key,values[i]])):{};}catch{raw={};}
  }
  return Object.fromEntries(nutrientDefinitions.filter(n=>typeof raw?.[n.key]==='number'&&Number.isFinite(raw[n.key])&&raw[n.key]>=0&&raw[n.key]<=n.maximum).map(n=>[n.key,raw[n.key]]));
}
export const saltFromSodium = sodium => sodium == null ? null : sodium * 2.5 / 1000;
