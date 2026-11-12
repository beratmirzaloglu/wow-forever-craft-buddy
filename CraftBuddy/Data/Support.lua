-- Ways to support CraftBuddy (docs/04-UI-UX.md §4.10, ADR-035): what the Support page shows
-- (UI/Shell/SupportPage.lua). Kept by hand; the same links and addresses are on the CurseForge page
-- (docs/curseforge/PROJECT.md) and in .github/FUNDING.yml, and tests/support_spec.lua checks that
-- they agree. Names, networks, links and addresses are shown as they are (never translated).
--
--   links    id, name, url, descKey (one line under the name)
--   wallets  id, name (coin and ticker), network (the chain to send on), address
--   thanks   names of supporters who said yes to being listed (ADR-040): the name they gave on Buy Me a Coffee or
--            the one they asked for. No amounts and no order here: the page sorts them alphabetically. Take a name
--            out at once when its owner asks.
--
-- An entry without a url or address is left off the page; with no wallets the crypto card hides, with no names the
-- thanks card.
local ADDON_NAME, ns = ...

ns.Data.Support = {
  links = {
    { id = "coffee", name = "Buy Me a Coffee", url = "https://buymeacoffee.com/nestie", descKey = "SUPPORT_COFFEE_DESC" },
    -- Off for now (2026-10-25): the repository is private. A url turns it back on.
    { id = "sponsors", name = "GitHub Sponsors", url = nil, descKey = "SUPPORT_SPONSORS_DESC" },
  },
  wallets = {
    { id = "usdt-trc20", name = "Tether (USDT)", network = "Tron (TRC-20)", address = "TXDtCu6dMR9HMVmAGDHBeLcyWXfTVmjGdY" },
  },
  thanks = {},
}
