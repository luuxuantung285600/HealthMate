import unittest
from enrich_micronutrients import compatible_additions, valid


class NutrientSourceValidation(unittest.TestCase):
    def test_official_row_with_sugar_above_carb_is_not_invented_or_copied(self):
        food = {'id': 'vn2007-5010', 'carbsGPer100g': 3.6, 'fatGPer100g': .2}
        values = {'sugar': 7.89, 'vitaminC': 9, 'vitaminD': 0}
        filtered, excluded = compatible_additions(food, values)
        self.assertEqual(filtered, {'vitaminC': 9, 'vitaminD': 0})
        self.assertEqual(excluded[0]['reason'], 'component-exceeds-parent')
        self.assertEqual(values['sugar'], 7.89)  # Source evidence is retained.

    def test_fat_component_and_missing_zero_are_distinct(self):
        values, excluded = compatible_additions(
            {'id': 'test', 'carbsGPer100g': 10, 'fatGPer100g': 2},
            {'saturatedFat': 3, 'sugar': 0})
        self.assertEqual(values, {'sugar': 0})
        self.assertEqual(len(excluded), 1)
        for value in [True, float('nan'), float('inf'), -1, '3']:
            self.assertFalse(valid(value))
        self.assertTrue(valid(0))


if __name__ == '__main__':
    unittest.main()
