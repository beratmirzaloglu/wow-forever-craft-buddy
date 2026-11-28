# CraftBuddy — Claude Code Proje Rehberi

CraftBuddy, **World of Warcraft: Forever** için yazılan, modüler ve **hafif** bir **meslek** addon'udur. Nestie 3.7.1'in kodundan doğdu (ADR-071); Nestie'nin geçmişi `beratmirzaloglu/nestie-wow-forever-addon` reposunda.
Modülleri: **Meslekler** (tek tuşla balık, ses güçlendirici, yem, toplama oturumu, nerede tutulur, beceri rehberi, deri yüzülebilir ceset, takip hatırlatıcısı), **Kolaylıklar** (otomatik tamir, çöp satışı, hızlı yağma, satıcıda en iyi yiyecek, görevleri otomatik kabul / teslim, oyun çubuklarını gizle / fare üstünde göster; ADR-084), **Bilgi çubuğu**, yön oku (Nav Pill) ve adım adım yol tarifi. (Katmanlar ADR-092 ile kaldırıldı.)
Ana yüzey CraftBuddy'nin penceresidir. Minimap butonunun sağ tıkı hızlı menüyü açar. Yeni arayüz ve meslek özellikleri planı: [docs/26-V4-PROFESSIONS-PLAN.md](docs/26-V4-PROFESSIONS-PLAN.md), görsel hedef [docs/ui-mockup-v4.html](docs/ui-mockup-v4.html).
İki tema var: **Modern** (CraftBuddy'nin kendi görünümü) ve **Klasik** (oyunun kendi çerçeveleri, renkleri ve fontu; `UI/Widgets/Skin.lua`, ADR-081, [docs/04-UI-UX.md](docs/04-UI-UX.md) §2.0). Yeni her frame iki temada da doğru görünmeli.
**Her özellik kapatılabilir; hepsi kapalıyken addon yüklü değilmiş gibi olmalı** (olay, kanca, frame yok; ADR-072). İlk kurulumda kullanıcının seçtiği hazır bir set açık gelir (ADR-092); testler yine "hepsi kapalı" varsayılanlarıyla açılır (`tests/stubs/wow.lua` `WoW.QUIET`), ilk kurulum `tests/firstinstall_spec.lua`'da.
Meslek alanında başka addonlarla daha iyi deneyimle yarışırız (ADR-073); başka alanlarda ADR-060 geçerli: "başka bir addon bunu zaten iyi yapıyor mu?" Görev hedefleri ve rehberi, tehdit, savaş yazısı, ekipman danışmanı ve buff hatırlatıcısı bilerek yok (görevleri otomatik kabul ve teslim Kolaylıklar'da, ADR-094). Arayüz çubukları sadece gizle / fare üstünde göster olarak Kolaylıklar'da (ADR-084); çubuk yeniden çizen bir eylem çubuğu addonu değiliz.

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
| [docs/16-FEATURE-INFOBAR.md](docs/16-FEATURE-INFOBAR.md) | Bilgi çubuğu: koordinat, para, dayanıklılık, ping, FPS (P12) |
| [docs/22-FEATURE-ROUTES.md](docs/22-FEATURE-ROUTES.md) | Adım adım yol tarifi: uçuş, gemi, zeplin, yürüme; en kısa süre; haritada Shift + sağ tık (P17) |
| [docs/24-FEATURE-PROFESSIONS.md](docs/24-FEATURE-PROFESSIONS.md) | Meslekler: tek tuşla balık, ses güçlendirici, toplama oturumu ve geçmişi, deri yüzülebilir ceset işareti (P31), `Services/CVarGuard` (P20) |
| [docs/25-UI-REDESIGN.md](docs/25-UI-REDESIGN.md) | 2.0 arayüz yenilemesi: gruplar, hub sayfaları (Ekran, Hatırlatıcılar), Genel bakış, arama, yerleşim modu, ilk kurulum hazır ayarı (P23) |
| [docs/27-FEATURE-LAYERS.md](docs/27-FEATURE-LAYERS.md) | Katmanlar (kaldırıldı, ADR-092; geçmiş için) |
| [docs/26-V4-PROFESSIONS-PLAN.md](docs/26-V4-PROFESSIONS-PLAN.md) | **CraftBuddy planı**: kararlar, rakipler, "hepsi kapalı = yüklü değil", yeni arayüz, rehberler, kâr, kuyruk, disenchant, enchant, ışıltılar. Görsel: [docs/ui-mockup-v4.html](docs/ui-mockup-v4.html) |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Mimari karar kayıtları (ADR) |
| [docs/curseforge/PROJECT.md](docs/curseforge/PROJECT.md) | CurseForge proje alanları, iki dilli açıklama, logo, galeri (oyun görüntüleri, `tools/gallery/frame.js`), yeni sürüm yayınlama adımları. Reddit tanıtımı: [docs/curseforge/REDDIT.md](docs/curseforge/REDDIT.md) |
| [docs/ui-mockup.html](docs/ui-mockup.html) | Bugünkü (Nestie 2.0) arayüzün mockup'ı; yeni arayüz `ui-mockup-v4.html`. Önizleme: `node tools/serve-docs.js` → http://localhost:8765 (veya `.claude/launch.json` içindeki `docs-mockup`) |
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
5. **Renk, font, boşluk hardcode edilmez.** Hepsi `ns.UI.Theme` token'larından gelir. Token rol bildirir; rengi ve fontu tema çözer (Modern / Klasik, ADR-081). Klasik görünüm resim çizmez, oyunun şablonunu kullanır (`UI/Widgets/Skin.lua`).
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
6. **Sürümler varsayılan olarak alpha çıkar** (`X.Y.Z-alpha.N`); kullanıcı oyunda denedikten sonra "full release" deyince aynı sürüm ekisiz çıkar. Adımlar: [docs/curseforge/PROJECT.md](docs/curseforge/PROJECT.md) §Yeni sürüm yayınlama.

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
