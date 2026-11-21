-- Recipe data access (P21-4b, ADR-053): Data/Recipes is built once, on first use, for the Professions
-- module's skill-up route.
--
--   Recipes:Rows(skillLine)     -> the line's positional rows (Data/Recipes/Generated.lua), {} without data
--   Recipes:Trainers(skillLine) -> who teaches its trainer recipes: { { npc, ... } } (a row's 11th field indexes it)
local ADDON_NAME, ns = ...

local type = type

local Recipes = {}
ns.Services.Recipes = Recipes

local data

local function load()
  if not data then
    data = type(ns.Data.LoadRecipes) == "function" and ns.Data.LoadRecipes() or { lines = {} }
  end
  return data
end

function Recipes:Rows(line)
  if not line then return {} end
  return load().lines[line] or {}
end

function Recipes:Trainers(line)
  if not line then return {} end
  return (load().trainers or {})[line] or {}
end
