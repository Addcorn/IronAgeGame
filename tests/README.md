# Tests

Run from the project folder. Each prints `FAILS 0` when all is well. They save
to `user://test_save.json`, so your own save is left alone.

    godot --headless --path . -s res://tests/economy_test.gd
    godot --headless --path . -s res://tests/house_test.gd

- `economy_test.gd`: no stock goes below zero, coin only appears by minting,
  muster figures add up, save and load keep stocks. Takes a few minutes.
- `house_test.gd`: governments, traits, orders taking time to travel, saving
  the household, and twenty years of family life.
