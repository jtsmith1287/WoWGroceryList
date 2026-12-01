# GroceryList Lua tests

Run the complete suite from the project root with:

```text
lua tests\run.lua
```

The runner discovers and executes every `*.test.lua` file directly inside `tests`, in sorted order. Each file runs in a fresh Lua environment, so mocked game globals do not leak between tests. Add a new test by placing another `*.test.lua` file in this folder; `TestSupport.lua` contains shared assertions and addon-loading helpers and is not included in discovery.

The tests use Lua 5.1 and mocked WoW APIs. They cover addon logic without requiring the WoW client or rendering UI frames.