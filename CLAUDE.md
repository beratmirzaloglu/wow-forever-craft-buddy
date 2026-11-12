# CraftBuddy — Claude Code Proje Rehberi

CraftBuddy, **World of Warcraft: Forever** için yazılan, modüler ve **hafif** bir yardımcı araç addon'udur.
Modülleri: **Kolaylıklar** (otomatik tamir, çöp satışı, hızlı yağma…), **Görevler**, **Meslekler**, **Ekipman**, **Bufflar** (eksik buff ve takip yeteneği hatırlatıcısı), **Ekran** hub'ı (Bilgi çubuğu, Tehdit, Savaş Yazısı, Arayüz), CraftBuddy'nin yön oku ve adım adım yol tarifi.
Ana yüzey CraftBuddy'nin penceresidir: Genel bakış, modül sayfaları ve ayarlar. Minimap butonunun sağ tıkı hızlı menüyü açar.
3.0'da (ADR-060) başka addonların daha iyi yaptığı özellikler çıkarıldı: NPC bulucu ve dürbün menüsü (Questie), silah eğitmenleri, Zindan Rehberi (oyunun Dungeon Journal'ı), dikişsiz harita (OpenMap), müzayede (Auctionator) ve eğitim listesi. Bunları geri ekleme; yeni bir özellik önce "başka bir addon bunu zaten iyi yapıyor mu?" sorusundan geçer.
İleride yeni modüller eklenebilir; mimari buna göre kuruldu.

> Bu dosya her oturumun giriş noktasıdır. Koda dokunmadan önce ilgili dokümanı oku.

## Doküman haritası

| Dosya | Ne zaman okunur |
|---|---|
| [docs/00-VISION.md](docs/00-VISION.md) | Kapsam, kullanıcı hikayeleri, MVP sınırı |
| [docs/01-TARGET-CLIENT.md](docs/01-TARGET-CLIENT.md) | WoW Forever API gerçekleri, doğrulanacaklar listesi |
| [docs/02-ARCHITECTURE.md](docs/02-ARCHITECTURE.md) | Klasör yapısı, katmanlar, modül sistemi, olaylar, SavedVariables |
| [docs/03-DATA.md](docs/03-DATA.md) | Statik veri (silah kuralları, meslekler, bufflar), üretilen veri (görev hedefleri, balık, yol, tarif) ve veri tazeleme hattı |
| [docs/04-UI-UX.md](docs/04-UI-UX.md) | Tasarım sistemi, bileşenler, ekranlar, etkileşimler |
| [docs/07-MINIMAP-WAYPOINT.md](docs/07-MINIMAP-WAYPOINT.md) | CraftBuddy waypoint'inin minimap pin'i ve waypoint sağlayıcıları (TomTom → Blizzard → CraftBuddy → sohbet) |
| [docs/08-ROADMAP.md](docs/08-ROADMAP.md) | **Görev listesi**: sıradaki iş buradan alınır |
| [docs/09-TESTING.md](docs/09-TESTING.md) | Test stratejisi, oyun içi kontrol listesi |
| [docs/10-ADDING-MODULES.md](docs/10-ADDING-MODULES.md) | Yeni modül ekleme rehberi |
| [docs/11-LOCALIZATION.md](docs/11-LOCALIZATION.md) | Tam Türkçe/İngilizce destek, sözlük, Locale API, anında dil değişimi |
| [docs/12-COMPATIBILITY.md](docs/12-COMPATIBILITY.md) | Diğer addonlarla uyumluluk kuralları, yumuşak entegrasyonlar, test matrisi |
| [docs/13-FEATURE-CONVENIENCES.md](docs/13-FEATURE-CONVENIENCES.md) | Kolaylıklar modülü: otomatik tamir, çöp satışı (P11) |
| [docs/14-FEATURE-NAVIGATION.md](docs/14-FEATURE-NAVIGATION.md) | CraftBuddy'nin kendi yön oku (Nav Pill), CraftBuddy waypoint sağlayıcısı (P11) |
| [docs/15-FEATURE-QUESTS.md](docs/15-FEATURE-QUESTS.md) | Görevler modülü: otomatik kabul/teslim, nameplate görev işareti (P12) |
| [docs/16-FEATURE-INFOBAR.md](docs/16-FEATURE-INFOBAR.md) | Bilgi çubuğu: koordinat, para, dayanıklılık, ping, FPS (P12) |
| [docs/17-FEATURE-SKILLS.md](docs/17-FEATURE-SKILLS.md) | Yetenekler modülü: eksik buff ve takip yeteneği hatırlatıcısı, savaşta atılan buff (P12, P30) |
| [docs/18-FEATURE-INTERFACE.md](docs/18-FEATURE-INTERFACE.md) | Arayüz modülü: çanta çubuğu ve mikro menü gizle / fare üstünde göster (P13) |
| [docs/19-FEATURE-THREAT.md](docs/19-FEATURE-THREAT.md) | Tehdit modülü: oyundaki hasar sayacı görünümünde tehdit sayacı, aggro uyarısı (P14) |
| [docs/20-FEATURE-GEAR.md](docs/20-FEATURE-GEAR.md) | Ekipman modülü (gear advisor): yetenek ağacı başına yükseltme yüzdesi, yeşil oklar, Pawn metni (P15) |
| [docs/22-FEATURE-ROUTES.md](docs/22-FEATURE-ROUTES.md) | Adım adım yol tarifi: uçuş, gemi, zeplin, yürüme; en kısa süre; haritada Shift + sağ tık (P17) |
| [docs/23-FEATURE-COMBATTEXT.md](docs/23-FEATURE-COMBATTEXT.md) | Savaş Yazısı: oyunun hasar sayılarının fontu, boyutu ve hareketi; önizleme; değerleri geri verme (P19) |
| [docs/24-FEATURE-PROFESSIONS.md](docs/24-FEATURE-PROFESSIONS.md) | Meslekler: tek tuşla balık, ses güçlendirici, toplama oturumu ve geçmişi, deri yüzülebilir ceset işareti (P31), `Services/CVarGuard` (P20) |
| [docs/25-UI-REDESIGN.md](docs/25-UI-REDESIGN.md) | 2.0 arayüz yenilemesi: gruplar, hub sayfaları (Ekran, Hatırlatıcılar), Genel bakış, arama, yerleşim modu, ilk kurulum hazır ayarı (P23) |
| [docs/26-V4-PROFESSIONS-PLAN.md](docs/26-V4-PROFESSIONS-PLAN.md) | Meslek odaklı yeniden yapılanma önerisi (4.0): kararlar, rakipler, "hepsi kapalı = yüklü değil", yeni arayüz, ad, aşamalar. Görsel: [docs/ui-mockup-v4.html](docs/ui-mockup-v4.html) |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Mimari karar kayıtları (ADR) |
| [docs/curseforge/PROJECT.md](docs/curseforge/PROJECT.md) | CurseForge proje alanları, iki dilli açıklama, logo, galeri (`tools/gallery/shoot.js`), yeni sürüm yayınlama adımları |
| [docs/ui-mockup.html](docs/ui-mockup.html) | Görsel hedef: UI bu mockup'a benzemeli. Önizleme: `node tools/serve-docs.js` → http://localhost:8765 (veya `.claude/launch.json` içindeki `docs-mockup`) |
| [tools/CraftBuddyProbe/README.md](tools/CraftBuddyProbe/README.md) | P0-2: Forever istemcisinde API doğrulama adımları |

## Skill'ler (`.claude/skills/`)

- `wow-forever-api`: Forever istemcisine Lua yazarken (API, secret values, kaldırılan fonksiyonlar).
- `craftbuddy-module`: Yeni modül oluştururken veya modül sözleşmesine dokunurken.
- `craftbuddy-ui`: Herhangi bir frame, widget veya ekran yazarken.
- `craftbuddy-data`: Statik veri (silah kuralı, buff, meslek) eklerken veya üretilen veriyi (görev hedefleri, balık, yol, tarif) yeniden üretirken.
- `craftbuddy-i18n`: Kullanıcıya görünen **herhangi bir** metin eklerken veya değiştirirken (TR/EN, oyun terimleri, biçimlendirme).

## Altın kurallar

1. **Hedef istemci WoW Forever'dır (Interface `16001`, Mainline tabanlı API).** Klasik (1.12/1.15) API'lerini varsayma. Şüphedeysen `Core/Compat.lua` üzerinden yoklama (probe) yap. Bkz. `docs/01-TARGET-CLIENT.md`.
2. **Lua 5.1.** `goto`, `//`, bitwise operatörler, `_ENV`, `require` yok. Bit işlemleri için `bit` kütüphanesi.
3. **Global kirletme yok.** Her dosya `local ADDON_NAME, ns = ...` ile başlar. Tek public global: `CraftBuddy`.
4. **Modüller birbirini çağırmaz.** Sadece `ns.Services.*`, `ns.UI.*`, `ns.Data.*` ve olay veri yolunu (`ns.Bus`) kullanır.
5. **Renk, font, boşluk hardcode edilmez.** Hepsi `ns.UI.Theme` token'larından gelir.
6. **Addon baştan sona Türkçe ve İngilizce.** Kullanıcıya görünen her metin `L` üzerinden gelir (`L.KEY`, `L:F`, `L:P`, `L:Term`). Her anahtar hem `enUS` hem `trTR` dosyasında bulunur; parite testi (`tests/locale_spec.lua`) kırılırsa görev bitmemiştir. Oyun terimleri (silah, meslek, sınıf) `L:Term` ile. Bkz. `docs/11-LOCALIZATION.md`.
7. **Hard dependency yok.** TomTom gibi addonlar `OptionalDeps` ve özellik algılama ile kullanılır.
8. **Saf mantık WoW API'sinden ayrı tutulur** (`Modules/*/Logic.lua`, `Services/Routing` rota bulma vb.). Böylece `tests/` altında offline test edilebilir.
9. **Secret value'lara dokunmadan önce `ns.Compat.IsSecret(v)` ile kontrol et.** Savaşta birim adları, GUID ve can değerleri gizli olabilir.
10. **Blizzard UI'ına dokunurken sadece desteklenen kancaları kullan** (`hooksecurefunc`, `TooltipDataProcessor`, `MenuUtil.CreateContextMenu` ile kendi menülerin). Blizzard frame'lerinin metotlarını üzerine yazma; taint üretir.
10b. **Diğer addonlarla iyi komşu ol.** CraftBuddy ne kendi hata verir ne de başka bir addonun bozulmasına yol açar: başkalarının frame, menü öğesi, tooltip veya CVar'ına dokunulmaz; ortak `GameTooltip` yerine `CraftBuddyTooltip`; başka addon API'leri sadece varlığı kontrol edilerek ve `SafeCall` içinde kullanılır; her entegrasyon kapatılabilir. Bkz. `docs/12-COMPATIBILITY.md`.
11. **Bir görev bittiğinde:** kabul kriterleri sağlandı mı, `tests/run.lua` geçiyor mu, oyun içi kontrol listesi (`docs/09-TESTING.md`) uygulandı mı? `docs/08-ROADMAP.md` içinde görevi `[x]` yap.

## Çalışma akışı

1. `docs/08-ROADMAP.md` dosyasından sıradaki `[ ]` görevi seç (bağımlılıklarına bak).
2. Görevin referans verdiği doküman bölümünü oku, ilgili skill'i yükle.
3. Küçük, kendi içinde tutarlı commit'ler at (`feat(weapons): ...`, `fix(core): ...`).
4. Oyunda `/reload` ile test et, sonra `lua5.1 tests/run.lua` ile offline testleri çalıştır.
5. Yeni bir karar aldıysan `docs/DECISIONS.md` dosyasına ADR ekle. API hakkında yeni bir gerçek öğrendiysen `docs/01-TARGET-CLIENT.md` doğrulama tablosunu güncelle.

## Dil

- Dokümanlar Türkçe, kod (tanımlayıcılar, yorumlar, commit mesajları) İngilizce.
- Addon arayüzü **tam iki dillidir**: Türkçe ve İngilizce. İlk girişte kullanıcı dili seçer, ayarlardan `/reload` olmadan değiştirebilir. Türkçe arayüzde oyun terimleri "Türkçe" veya "Orijinal (İngilizce)" gösterilebilir.
- Oyun istemcisinin `trTR` locale'i yok, bu yüzden dil `GetLocale()` ile değil CraftBuddy ayarıyla belirlenir.
- NPC, bölge, şehir ve kıta adları oyun istemcisinden gelir ve bilerek çevrilmez.

## Repo yapısı (özet)

```
/                     ← repo kökü (bu dosya)
├─ CraftBuddy/            ← oyuna kopyalanan/junction yapılan addon klasörü
├─ tools/             ← veri üretim hattı, CraftBuddyProbe
├─ tests/             ← offline Lua testleri
├─ docs/              ← plan ve spesifikasyonlar
└─ .claude/skills/    ← proje skill'leri
```
