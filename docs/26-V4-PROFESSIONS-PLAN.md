# 26 · Meslek odaklı yeniden yapılanma (4.0 önerisi)

> **Durum:** Öneri, kullanıcı kararı bekliyor (2026-11-12). Görsel taslak: [ui-mockup-v4.html](ui-mockup-v4.html), görüntüler `node tools/gallery/shoot-v4.js`.
> Kararlar netleşince bu doküman ADR-071 … ve `08-ROADMAP.md` P39+ görevlerine dönüşür.

## 1. Kullanıcının kararları (2026-11-12)

| Konu | Karar |
|---|---|
| Tehdit sayacı | Çıkar |
| Savaş Yazısı | Çıkar |
| Arayüz (çanta çubuğu, mikro menü) | Çıkar |
| Görevler | Çıkar |
| Ekipman danışmanı | Çıkar (beceri rehberinin yükseltme kaynağı Pawn ve ForeverGear kalır) |
| Bufflar | Çıkar; **takip yeteneği hatırlatıcısı (Find Herbs, Find Minerals) kalır** |
| Kolaylıklar | Otomatik tamir, çöp satışı, hızlı yağma, satıcıda en iyi yiyecek kalır (sosyal yanıtlar çıkar) |
| Bilgi çubuğu | Kalır ve meslek öğeleriyle genişler (§5) |
| Navigasyon | Bütünüyle kalır: waypoint, Nav Pill, adım adım rota, haritada Shift + sağ tık. Ek olarak oyuncu "oraya nasıl giderim?" diye sorabilmeli (§4.5) |
| Sürüm | 4.0 (ya da yeni bir addon olarak 1.0, §7) |
| Arayüz | Baştan düşünülebilir; bugünkü görünüme benzemek zorunda değil. Çok anlaşılır, sade ve göze güzel gelmeli |
| Kapanabilirlik | Neredeyse her özellik Ayarlar'dan kapanır; **hepsi kapalıyken addon yüklü değilmiş gibi olmalı** (§3) |

Eklenecekler (hepsi onaylandı):

1. Malzeme ve alışveriş listesi (yol planından; çanta, banka, alt karakter düşülür; Auctionator'a gönder)
2. Malzeme tooltip'i ("Terzilik yolunda 60 gerekli, sende 34")
3. Karakterler arası meslek özeti ve tarif tooltip'i ("Thorin biliyor, Kaelin öğrenebilir")
4. Rütbe sınırı hatırlatıcısı
5. Toplama oturumu analizi (bölge ve meslek başına saatlik kazanç)
6. Toplama noktası işareti ve beceri rengi
7. Toplama noktası hafızası (**varsayılan kapalı**)
8. Meslek bekleme süreleri
9. Tarif kaynağı ve waypoint

## 2. Rakipler: ADR-060 sorusu dürüstçe

Forever'da meslek alanı kalabalık (CurseForge, 2026-11-12):

| Addon | Ne yapıyor | Bizimle örtüşme |
|---|---|---|
| **ForeverArtisan** (33,5 bin indirme, 3 gün önce güncellendi) | 12 meslek; hedef beceriye fiyatlı alışveriş listesi, kâr sıralaması, toplama kayıtları, tek tuşla balık + yem, Camping bekleme süreleri, eğitmen ve satıcı rehberi + waypoint, NPC meslek unvanları | Çok yüksek |
| **TradeCraft** (Forever) | En ucuz/hızlı beceri yolu, puan olasılığı, Auctionator'a alışveriş listesi | Yol planı ve alışveriş listesi |
| **My Forever Profession** | Rütbe öğrenilebilir olunca uyarı | Rütbe hatırlatıcısı |
| **Craftable**, **CraftReady** | Çantadakiyle yapılabilecekler, eksikler | Alışveriş listesi |
| **Craftwise** | Tarif başvuru kitabı (TradeSkillInfo benzeri) | Tarif kaynağı |
| **CraftBoard**, **Craft Alert** | Lonca zanaatkâr dizini, Trade sohbetinde talep yakalama | Yok |

ADR-060'ın kuralı ("başka bir addon iyi yapıyorsa yapma") bu dönüşümle çatışıyor. Öneri: kuralı **meslek alanı için** şöyle değiştirmek: *Nestie bu alanda daha iyi deneyimle yarışır; başka alanlarda kural aynen geçerli.* Farkımız:

- **Sadelik ve görünüm:** "Bugün" yapılacaklar listesi, meslek başına tek sayfa, tek arama paleti (§4).
- **Gerçek yol bulma:** rakipler waypoint koyar; biz uçuş, gemi, zeplin ve tram dahil adım adım en kısa rotayı veririz (mevcut `Services/Routing`).
- **Tam Türkçe ve İngilizce.** Forever'da Türkçe meslek addonu yok.
- **Sıfır iz:** hepsi kapalıyken hiçbir olay, kanca ya da frame yok (§3).
- Var olan ve rakiplerde olmayan parçalar: deri yüzülebilir ceset işareti, oyuncunun tuş atamalarını bozmayan tek tuşla balık, "nerede tutulur" balık verisi.

Doğrulanacak Forever gerçekleri (01'e V-satırı olarak): ForeverArtisan'ın bahsettiği **Camping** (kamp eşyaları, bekleme süreleri, kamp ateşi kitleri) bir meslek mi? My Forever Profession'a göre bir sonraki rütbe sınıra gelmeden öğrenilebiliyor; rütbe hatırlatıcısının kuralı buna göre kurulur.

## 3. "Hepsi kapalı = yüklü değil" (ADR önerisi)

Bugünkü ilke ("kapalı bir özellik hiçbir olay dinlemez") genişler:

1. **Olay yok:** kapalı özellik hiçbir olay kaydetmez, ticker ya da `OnUpdate` çalıştırmaz.
2. **Frame yok:** çizim yüzeyleri (panel, çubuk, işaret, HUD) ilk açılışta oluşturulur; kapalıyken gizli ve olaysız.
3. **Kanca yok:** `hooksecurefunc` ve `TooltipDataProcessor` geri alınamaz. Bu yüzden kanca sadece özellik **ilk kez açıldığında** kurulur ve kapalıyken ilk satırda döner. Hiç açılmamış bir özelliğin kancası hiç yoktur.
4. **CVar yok:** `CVarGuard` sahipleri kapanınca oyuncunun değeri geri gelir (bugün de böyle).
5. **Veri yok:** büyük tablolar (tarif, balık, rota, nokta) ilk ihtiyaçta yüklenir.
6. **Minimap butonu kapatılabilir;** o zaman pencereye `/<komut>` ile ulaşılır.
7. **Ölçülebilir:** `/<komut> debug footprint` açık özellik, kayıtlı olay, kurulu kanca ve frame sayısını yazar. Kabul kriteri: hepsi kapalıyken olay 0 (giriş için gereken `ADDON_LOADED`/`PLAYER_LOGIN` dışında), kanca 0.
8. **İlk kurulum** (§4.8): oyuncu ne yaptığını seçer; seçmediği her şey kapalı başlar. "Hiçbirini açma" seçeneği var.

## 4. Arayüz ve deneyim (görsel: `ui-mockup-v4.html`)

### 4.1 İlkeler

1. **Her ekran tek bir soruya cevap verir.** Bugün: "ne yapmalıyım?"; meslek sayfası: "bu meslekte sırada ne var?"; palet: "nereye?".
2. **Mesleklerin kenar çubuğunun kendisidir.** Araç listesi yerine oyuncunun meslekleri; her biri becerisini ve rengini taşır.
3. **Kullanmak ve ayarlamak ayrıdır.** Sayfalarda bilgi ve eylem; anahtarlar tek yerde, Ayarlar → Özellikler'de.
4. **Bir ekranda bir birincil eylem** (altın düğme).
5. **Renk anlam taşır:** her mesleğin bir rengi (ikon, çubuk, grafik); oyunun tarif renkleri aynen; sarı = dikkat, yeşil = hazır.
6. **Daha az kutu, daha çok boşluk.** Gruplar boşluk ve küçük başlıkla ayrılır; kart sadece vurgu içindir.

### 4.2 Bilgi mimarisi

```
[Ara veya git  N]
Bugün                     ← yapılacaklar
MESLEKLERİM               ← karakterin meslekleri, dinamik
  Terzilik      142
  Madencilik    150
  Balıkçılık     88
  Aşçılık        61
GENEL
  Karakterler             ← alt'lar ve bekleme süreleri
  Araçlar                 ← Kolaylıklar, Bilgi çubuğu
──────
Ayarlar
```

Meslek sayfasının sekmeleri mesleğe göre:

| Meslek türü | Sekmeler |
|---|---|
| Zanaat (Terzilik, Demircilik…) | Yol · Alışveriş · Tarifler · Yükseltmeler |
| Toplama (Madencilik, Bitki, Deri) | Oturum · Analiz · Noktalar |
| Balıkçılık | Tek tuş · Nerede tutulur · Oturum |
| Aşçılık, İlk yardım | Yol · Alışveriş · Tarifler |

### 4.3 Ekranlar

| # | Ekran | Ne gösterir |
|---|---|---|
| 1 | **Bugün** | Yapılacaklar: rütbe sınırı ("Expert'i öğren · yol ~3 dk" + Yol tarifi), hazır bekleme süresi, eksik malzeme, çantadakiyle kazanılacak puan. Altında haftalık özet (toplama süresi, kazanç, beceri) |
| 2 | **Meslek → Yol** | Başlıkta beceri, rütbe sınırları işaretli tek çubuk. "Sıradaki" büyük kart (tarif, aralık, yapım, olasılık, maliyet, "Meslek penceresinde aç"); altında zaman çizelgesi olarak sonraki adımlar, eğitmen adımı dahil |
| 3 | **Meslek penceresinin yanında panel** | Oyunun penceresine yapışık, aynı boyda. Sıradaki · Alışveriş · Yükseltme. Alışveriş: malzeme başına sende/gerekli çubuğu, sayılan yerler (çanta, banka, alt'lar), eksiklerin değeri, `Auctionator'a gönder` |
| 4 | **Toplama → Analiz** | "En iyi yerin" kartı, bölge başına saatlik kazanç çubukları. Ekranda büyük sayaçlı oturum kartı. Noktalar açıksa dünya haritasında maden ve bitki noktaları (eskiler soluk) |
| 5 | **Ara veya git paleti** | Kısayolla ekranın ortasında açılır: yer, eğitmen, tarif satıcısı, kayıtlı nokta, balık suyu, ayar. Enter: rota kartı + Nav Pill. Shift + Enter: sadece işaretle |
| 6 | **Bilgi çubuğu** | §5 |
| 7 | **Karakterler** | Karakter başına meslekler (renkli çubuk, sınırda sarı), bekleme süreleri |
| 8 | **Ayarlar → Özellikler, ilk kurulum** | Bütün anahtarlar üç grupta, grup başına sayaç ve "Hepsini aç"; üstte durum ("Hiçbir özellik açık değil · hiçbir olay dinlenmiyor"). İlk kurulum: Toplama / Zanaat / Balıkçılık / Yol bulma |

### 4.4 Tasarım token'ları (öneri; `UI/Theme.lua` yeniden yazılır)

| Token | Değer | Not |
|---|---|---|
| `bg.window` | `#101115` @ 97% | |
| `bg.side` | `#0C0D10` | Kenar çubuğu pencereden bir ton koyu, ayrı başlık şeridi yok |
| `surface.1/2/3` | `#16181D` / `#1D2026` / `#262A32` | Kart / hover / seçili |
| `line`, `line.strong` | beyaz @ 7% / 12% | |
| `text.1/2/3` | `#F4F2EE` / `#A9ABB2` / `#6F727B` | Sıcak beyaz |
| `gold` | `#F2B45C` | Marka ve birincil eylem; düğme metni `#1B1206` |
| `ok`, `warn`, `bad` | `#6FD39A`, `#F2C35C`, `#EE7A68` | |
| `prof.*` | Terzilik `#A88BF5`, Madencilik `#E0955E`, Balıkçılık `#52BCD2`, Aşçılık `#F07F5E`, Bitki `#74CF87`, Deri `#CFA77C` (kalanlar aynı açıklıkta seçilir) | Mesleğin rengi |
| Yarıçap | pencere 14, kart 12, kontrol 8 | 9-slice dokuları yeniden üretilir |
| Tipografi | başlık 20/600, bölüm 14/600, gövde 12.5/400, küçük 11.5, overline 10.5/600 + harf aralığı | Inter (paketli üç ağırlık) |

Hepsi oyunda yapılabilir: düz renkler, yuvarlatılmış 9-slice dokular, Inter. CSS'teki `color-mix` yerine token'ın %18'lik hali ayrı bir token olur.

### 4.5 "Oraya nasıl giderim?"

- **Palet** (`Ara veya git`): kısayol (varsayılan yok, oyuncu atar) ya da kenar çubuğundaki kutu. Bugünkü başlıktaki arama bununla birleşir.
- **Hedef türleri:** bölge ve şehir (istemci), uçuş noktası (`Data/Travel`), meslek eğitmeni (rütbe başına, `Data/Recipes` CMaNGOS eğitmen verisi), tarif satıcısı, kayıtlı toplama noktası, balık suyu (`Data/Fishing`), son aranan.
- **Sonuç:** en kısa süreli rota (`Services/Routing`), rota kartı, Nav Pill; TomTom varsa ona da gönderilebilir.
- **Eğitmen ve satıcı verisi:** 3.0'da kaldırılan NPC bulucu geri gelmez (ADR-060); sadece meslek eğitmenleri ve tarif satıcıları, tarif verisinin içinden.

## 5. Bilgi çubuğu: yeni öğeler

| Öğe | Gösterim | Tık |
|---|---|---|
| Meslek becerileri | Mesleğin ikonu + beceri; sınırdaysa sarı. Tooltip: hepsi çubuklarıyla, rütbe uyarısı | Meslek penceresi; sağ tık: o meslek sayfası |
| Aktif oturum | Yeşil nokta, süre, saatlik kazanç | Duraklat / sürdür; sağ tık: bitir |
| Sıradaki bekleme süresi | En yakın biten (`Mooncloth 2s 14dk`) ya da hazır olan (yeşil) | Karakterler → Bekleme süreleri |
| Alışveriş listesi | `5/7` | Plan paneli, Alışveriş |
| Yem süresi | Oltadaki yemin kalan süresi | — |
| Takip yeteneği | Aktif takip (Find Herbs/Minerals) | Değiştir (korumalı değilse, doğrulanacak) |
| Aktif hedef | Yön oku, ad, mesafe, varış süresi | Rota kartı |
| (mevcut) | Koordinat, para, dayanıklılık, çanta, ping, FPS, saat, XP, Hearthstone | |

- Öğeler anlamına göre gruplanır (Meslek · Yolculuk · Karakter), gruplar arasında ince ayırıcı.
- **LibDataBroker:** her öğe bir LDB nesnesi olarak da yayınlanır (ayar, varsayılan açık): Titan Panel, ElvUI ve ChocolateBar kullananlar aynı öğeyi kendi çubuğunda gösterir. İyi komşuluk (12) ve "başka addon zaten bir çubuk gösteriyor" sorununa çözüm.
- Savaşta gizle, fare üstüne gelince göster, dikey yerleşim: ayar.

## 6. Silinecek kod ve veri (özet)

- Modüller: `Threat`, `CombatText`, `Interface`, `Quests`, `Gear` (Arrows, Baganator, Tooltip), `Skills` (takip hatırlatıcısı Toplama'ya taşınır).
- Veri: `Data/Quests`, `WeaponRules`, `WeaponSkills`, `StatWeights`; `Buffs` sadece takip yeteneklerine iner; `Presets` yeniden yazılır.
- Servisler: `QuestLog`; `Upgrades`'den Nestie (Ekipman) kaynağı.
- Hub'lar: `Screen` (Ekran) hub'ı kalkar; Bilgi çubuğu Araçlar'a.
- Sözlük anahtarları, testler (`tests/*_spec.lua`), dokümanlar (15, 17, 18, 19, 20, 23), galeri.
- SavedVariables: kaldırılan modüllerin anahtarları ilk girişte silinir (yeni addon olursa gerek yok).

## 7. Ad ve yayın

### 7.1 Yeni addon mu, 4.0 mı?

Ad her iki yolda da değişiyor. Asıl soru: yeni addon, **Nestie'nin CurseForge sayfası, kullanıcıları ve kayıtlı verisi** üzerine mi kurulsun, yoksa onlardan ayrı mı başlasın?

**İki yol:**

- **A · Nestie 4.0.0:** aynı CurseForge projesi (ID 1762075), aynı klasör (`Nestie`), aynı SavedVariables. Görünen ad (`## Title`), açıklama ve logo değişir.
- **B · Yeni addon 1.0.0:** yeni CurseForge projesi, yeni klasör (`CraftNest`), yeni SavedVariables. Nestie 3.7 olduğu gibi kalır.

**Karşılaştırma:**

| Ölçüt | A · Nestie 4.0 | B · Yeni addon |
|---|---|---|
| **Mevcut kullanıcı** | Otomatik güncellemeyle görevler, tehdit, Savaş Yazısı, arayüz, ekipman ve bufflar bir sabah kaybolur. Görevler için yükleyen biri meslek addonu bulur: kötü yorum ve kaldırma riski | Kimse bir şey kaybetmez. Nestie'yi seven kalır, meslekle ilgilenen yeniye geçer |
| **İndirme sayısı ve sıralama** | Kalır | Sıfırdan başlar |
| **Keşfedilme** | Eski sayfanın geçmişi, kategorileri ve aramalardaki yeri yeni amaçla uyuşmaz. Adı ve açıklaması değişen bir proje "yeni" listelerinde görünmez | Professions kategorisinde yeni bir sayfa; "yeni çıkanlar" listesinde görünür. Adı, açıklaması ve galerisi baştan meslek için |
| **Kayıtlı veri** | Klasör `Nestie` kalırsa korunur: ayarlar, oturum geçmişi, balık tuşu. Klasör adı değişirse oyun eski veriyi yüklemez; bu yüzden klasör `Nestie` kalmak zorunda (ad ile klasör farklı olur) | Temiz başlar. Nestie de yüklüyse ilk açılışta "Nestie'den aktar" ile oturum geçmişi, balık tuşu ve meslek ayarları alınır (iki addon aynı oturumda yüklüyse `NestieDB` okunabilir) |
| **Kimlik** | İçeride her yerde Nestie kalır: klasör, `Nestie` global'i, `NestieDB`, `/nestie`, kısayol adları. Yarı yenilenmiş bir addon | Ad, klasör, komut, global, dokular baştan tutarlı |
| **İkisi birden yüklüyse** | Söz konusu değil | Balık tuşu, deri işareti, Nav Pill, bilgi çubuğu ikiye katlanır. Çözüm: Nestie'ye son bir sürüm (3.8): yeni addon yüklüyse kendi meslek, navigasyon ve bilgi çubuğu özelliklerini kapatır ve bunu bir kez söyler. Böylece Nestie'nin görevlerini ve tehdit sayacını isteyen ikisini birlikte kullanabilir |
| **Bakım** | Tek proje | Nestie bakım moduna geçer: sadece istemci kırarsa düzeltme. Sayfasına "Meslekler için yeni addon: …" notu |
| **Yayın hattı** | Değişmez | Kolay: TOC'ta yeni `X-Curse-Project-ID`, `.pkgmeta`'da `package-as`. Yeni proje CurseForge onayından geçer (birkaç gün sürebilir) |
| **Kod ve geçmiş** | Aynı depo | Aynı depo kalabilir (git geçmişi korunur, klasör yeniden adlandırılır); Nestie 3.x bakımı için `nestie-3.x` dalı |

**Değerlendirme:**

- A'nın tek güçlü yanı indirme sayısı. Ama o sayı genel amaçlı bir addonu indirenlerden geliyor; meslek addonu arayan kişiye bir şey söylemiyor, Nestie'yi görevler için kuran kişiyi de kızdırıyor.
- A'da veriyi korumak için klasörün `Nestie` kalması gerekir. O zaman "komple yenilendi" iddiası yarım kalır: klasör, komut, global ve kayıt dosyası eski adı taşır.
- B'nin maliyeti (sıfırdan indirme, kısa süre iki proje) küçük ve geçici. Faydaları (kimse bir şey kaybetmez, temiz kimlik, doğru kategori, yeni çıkan görünürlüğü) kalıcı.
- Kalabalık meslek alanında (§2) ilk izlenim önemli: yeni bir sayfa, yeni galeri ve "neden farklı" anlatısı, adı değişmiş eski bir sayfadan daha güçlü başlar.

**Öneri: B, yeni addon 1.0.0.** Uygulama:

1. Nestie 3.8.0 (son özellik sürümü): yeni addon yüklüyse çakışan özelliklerini kapatır; yeni addonu tanıtan tek seferlik bir sohbet notu (kapatılabilir). CurseForge açıklamasının başına aynı not.
2. Yeni addon: aynı depoda yeni klasör ve ad; yeni CurseForge projesi; 1.0.0.
3. İlk açılış: Nestie yüklüyse "Nestie'den aktar" (oturum geçmişi, balık tuşu, meslek ayarları, rehber yeri). Nestie yüklü değilse sorulmaz.
4. Nestie 3.x bakımı `nestie-3.x` dalında; ana dal yeni addonun.

**A ne zaman daha doğru olur:** Nestie'nin indirmelerinin büyük kısmı zaten meslek özellikleri için geliyorsa (yorumlar ve istekler hep balık ve beceri rehberi hakkındaysa) ve sayfanın sıralaması gerçekten trafik getiriyorsa. Bunu en iyi CurseForge istatistiklerine bakarak sen bilirsin.

### 7.2 İsim önerileri

CurseForge'da arandı (2026-11-12). "Yok" = adla bir proje bulunamadı (slug 404, aramada yok); yayınlamadan önce CurseForge, WoWInterface ve Wago'da bir kez daha bakılmalı.

| Ad | Durum | Neden |
|---|---|---|
| **CraftNest** (önerim) | Yok | "Zanaat yuvası": ne yaptığını söyler, Nestie'nin mirasını ve logosunu (yuva) taşır, kısa, iki dilde okunur |
| **Hearthcraft** | Yok | Sıcak, WoW'u çağrıştırır (Hearthstone); zanaat açık, toplama ve balık daha az |
| **Tradewright** | Yok | "Trade skill" + "wright" (usta yapımcı); özgün ama Türkçe söylenişi zor |
| **Usta** | Yok | Türkçe "zanaat ustası", çok kısa ve akılda kalıcı; İngilizce oyuncuya anlam taşımaz |

Alınmış olanlar: TradeCraft, Journeyman, Whetstone, Mastercraft, Craftwise, Gatherwise, Toolbelt, ForeverArtisan, Artisan* (birkaç), Craftable, CraftReady.

## 8. Aşamalar (kararlardan sonra 08'e P39+ olarak)

| Aşama | İş | Bağımlılık |
|---|---|---|
| **A0** | Kararlar: ad, yeni addon / 4.0, tasarım yönü | — |
| **A1** | Temizlik (§6), testler yeşil, ADR'ler | A0 |
| **A2** | Sıfır iz altyapısı (§3): tembel kancalar, `debug footprint`, Özellikler sayfası, ilk kurulum | A1 |
| **A3** | Yeni kabuk ve tasarım sistemi (§4.4): token'lar, dokular, kenar çubuğu, Bugün, meslek sayfası iskeleti | A1 |
| **A4** | Zanaat: plan paneli (Sıradaki/Alışveriş/Yükseltme), alışveriş listesi + Auctionator, malzeme tooltip'i | A3 |
| **A5** | Karakterler: alt özeti, tarif tooltip'i, bekleme süreleri, rütbe hatırlatıcısı | A3 |
| **A6** | Toplama: analiz, nokta işareti ve beceri rengi, nokta hafızası (varsayılan kapalı) | A3 |
| **A7** | Yol: Ara veya git paleti, eğitmen ve tarif satıcısı hedefleri, tarif kaynağı + waypoint | A3, A5 |
| **A8** | Bilgi çubuğu öğeleri ve LDB | A4–A6 |
| **A9** | Oyunda doğrulama, galeri, CurseForge sayfası, yayın | hepsi |

## 9. Açık sorular

1. Ad (§7.2) ve yeni addon / 4.0 (§7.1).
2. Tasarım yönü (`ui-mockup-v4.html`) onaylanıyor mu; değişmesini istediğin bir ekran var mı?
3. Karakterler arası özet sadece aynı sunucudaki karakterler mi, hesaptaki hepsi mi? (Öneri: hepsi, sunucu adıyla.)
4. Alışveriş listesinde alt karakterlerin çanta ve bankası varsayılan olarak sayılsın mı? (Öneri: evet, kartta değiştirilebilir.)

## 10. İkinci tur istekleri ve araştırma (2026-11-12)

Her istek için önce en çok kullanılan addonların nasıl yaptığına bakıldı, sonra öneri. Görseller: `ui-mockup-v4.html` §9–§14.

### 10.1 "Bugün" sayfası ne işe yarıyor?

Pencere açılınca gelen başlangıç sayfası. Bütün özelliklerin "şu an yapabileceğin bir şey var" dediği yerleri tek listede toplar; her satırda bir cümle ve tek bir düğme: rütbe sınırındasın → Yol tarifi; bekleme süresi doldu → Tamam; malzeme eksik → Listeyi aç; çantadaki balıkla puan kazanırsın → Göster.

Kullanıcı adından ne olduğunu anlamadıysa ad yanlış. Öneri: adı **Yapılacaklar** (EN: *To do*) olsun; liste boşsa pencere doğrudan son açılan meslekle açılsın, sayfa kenar çubuğunda sadece bir rozetle (sayı) görünsün.

### 10.2 300'e kadar adım adım rehber

| Addon | Yöntem |
|---|---|
| Classic Profession Guide, Profplus, CraftSage, PLG | Elle yazılmış sabit yollar (wow-professions.com tarzı): "1–50 Linen Bandage ×50". Beceriye göre ilerler, malzeme ve banka sayısı, eğitmen yeri. İndirmeleri düşük (16–64) |
| TradeCraft (Forever) | Hesaplanan yol: en ucuz ya da en hızlı |

**Öneri:** sabit yol yerine **hesaplanan** yol (bugünkü yol planı motoru, `Logic.SkillUpPlan`) 300'e kadar genişler ve dört adım türü olur:

1. **Yap:** tarif ×N, beceri aralığı, malzeme durumu (sende / eksik / satıcıdan), maliyet. Eylem: `N tanesini yap` (§10.4), `Eksikleri Auctionator'a gönder`.
2. **Öğren:** rütbe (Journeyman, Expert, Artisan) ya da eğitmen tarifi; eğitmen, şehir, ücret. Eylem: `Git` (rota).
3. **Satın al:** satıcı tarifi; satıcı, yer, fiyat, sınırlı stok uyarısı. Eylem: `Git`.
4. **Topla:** malzemeyi kendin toplamak seçilirse; nerede, hangi beceriyle, tahmini saatlik. Eylem: `Git`.

- Üstte tek seçim: **Satın al · Topla · En ucuz** (malzeme maliyetini nereden sayacağı).
- Toplama meslekleri (Madencilik, Bitki, Deri) için rehber bölge aralıklarıdır: "65–125 Tin Vein · Redridge, Wetlands", becerine ve fraksiyonuna göre; veri CMaNGOS'un `gameobject` (maden, bitki) ve `creature` (deri) tablolarından üretilir (03'e yeni veri hattı).
- Tamamlanan adımlar katlanır; bulunduğun adım büyük kart. Beceri artınca kendiliğinden ilerler.

### 10.3 Maliyet ve kâr: satıcıdan alınabilen malzeme

| Addon | Malzeme fiyatı |
|---|---|
| **TradeSkillMaster** | Varsayılan `min(dbmarket, crafting, vendorbuy, …)`: en ucuz kaynak. `vendorbuy` sadece **sınırsız** satılan satıcı eşyaları; satıcıyı bir kez görünce öğrenilir |
| **Auctionator** | Profesyon penceresinde "To Craft" (malzemenin müzayede fiyatı) ve "Profit"; satıcı fiyatını ayrıca düşünmüyor |
| **CraftProfit Forever** (44,6 bin) | Satıcı malzemesi daha ucuzsa satıcı fiyatı; kendi yaptığın malzeme kendi maliyetinden; eğitmen ücretinin kaç yapımda geri döndüğü |

**Öneri:** malzeme fiyatı = **en ucuz kaynak**: satıcı (sınırsız satılıyorsa) · müzayede · kendi yapım maliyetin. Empty Vial, Leaded Vial, Coarse/Fine Thread, boyalar, Salt gibi eşyaların **satıcı fiyatı iki yerden** gelir: (1) CMaNGOS `npc_vendor` (stok sınırsız, `maxcount = 0`) ve `item_template.BuyPrice` ile üretilen tablo, (2) oyuncu bir satıcıyı açtığında okunan gerçek fiyat (itibar indirimi dahil). Kâr = satış − %5 müzayede payı − maliyet; satış fiyatı yoksa "satıcıya X". Her fiyatın kaynağı ve yaşı tooltip'te; 3 günden eski fiyat soluk.

### 10.4 Toplu craft

- Forever'ın meslek penceresi Mainline'ınki (`ProfessionsFrame`); istemcide `C_TradeSkillUI.CraftRecipe(recipeID, adet)` var (NestieProbe listesi). Oyunun kendi penceresinde adet kutusu ve "Create All" olabilir (doğrulanacak).
- **TSM** ve **CraftSim** kuyruk tutar; "Craft Next" bir tıkla bir satırın hepsini yapar (oyun art arda yapar), sonraki tık sonraki satır.
- **Öneri:** her yerden (rehber, Kâr sayfası, tarifin sağ tıkı) **kuyruğa ekle**; meslek penceresinin yanındaki panelde `Kuyruk` sekmesi; büyük düğme `Yap: Simple Chest ×20`, bir tık = bir satırın hepsi. Malzemesi eksik satır soluk ve eksiği yazar. Tuş atanabilir. Her yapım bir oyuncu tıkıdır (otomatik tıklama yok; oyunun kuralı).

### 10.5 Kolay disenchant

| Addon | Yöntem |
|---|---|
| **Molinari** | Çantada **Alt + tık**: imleç bir eşyanın üstüne gelince oraya güvenli bir eylem düğmesi (SecureActionButtonTemplate) konur; `spell`/`macrotext` + `target-bag`/`target-slot`. Alt bırakılınca güvenli kod parçası (snippet) ile gizlenir |
| **EasyEnchant** (Classic) | Ayrı bir pencere: bozulabilir eşyalar listesi, nadirlik filtresi, tek tıkla bozma, oturumluk ve kalıcı yoksay |
| **TSM Destroying** | "Destroy Next" düğmesi: her tık sıradaki eşya |

Forever'da güvenli kod parçaları derlenmiyor (01, satır "Secure snippet"), Molinari'nin gizleme yöntemi burada çalışmaz. **Öneri:** iki yol birlikte, snippet'siz:

1. **Çantada Alt + tık:** Alt basılıyken ve savaş dışındayken imlecin altındaki bozulabilir eşyaya altın çerçeveli güvenli düğme konur (konumlama ve gizleme savaş dışında normal kodla yapılabilir). Tooltip'te "Tıkla: disenchant · ≈ 18s · satarsan 9s".
2. **Disenchant penceresi:** bozulabilir eşyalar, her satırda "ne çıkar, ne eder, satarsan ne eder" ve öneri (`Boz` / `Sat`); büyük düğme `Boz: <sıradaki>`, her tık bir eşya. Ruhsal bağlı, set (Equipment Manager), korunan eşyalar listeye girmez; sağ tık: yoksay.

Çıkacak malzeme tablosu CMaNGOS `disenchant_loot_template`'ten üretilir.

### 10.6 Ses güçlendirici: başkalarının şamandırası

- Kullanıcının hatırladığı sorun: yandaki oyuncuların şamandıra sesleri de yükseliyor.
- **Neden:** bütün şamandıraların "balık vurdu" sesi aynı ses dosyası. Oyun bir sesin kimin şamandırasından geldiğini addona söylemez. **Fish in Peace** bunu açıkça yazıyor: başkalarının sesini susturmanın bilinen bir yolu yok. Angler, FishingBuddy ve Fisherman's Friend de bizim yaptığımızı yapıyor: efekt sesi tam, müzik ve ortam kısık.
- **Öneriler** (birlikte):
  1. **Atış seslerini sustur** (`MuteSoundFile`, olta atma sesleri): kendi atışını zaten tuşa basarak biliyorsun; kalabalıkta gürültünün yarısı gider, sadece "vurdu" sesleri kalır.
  2. **Dinleyici karakterde** (`Sound_ListenerAtCharacter`, doğrulanacak): ses kameradan değil karakterden duyulur; yakındaki kendi şamandıran uzaktakilerden daha yüksek gelir.
  3. **Ana ses varsayılanı %100 değil %70:** efekt tam açıkken uzaktaki şamandıralar duyulmayacak kadar kısılır.
  4. **Kalabalık uyarısı:** yakında başka balıkçı varsa kartta "Yakında başka balıkçılar var; sesleri seninkine karışabilir".
- Önce sorunu oyunda yeniden üretip (V-satırı) hangisinin işe yaradığını ölçmek lazım.

### 10.7 Işıltılar (Lueur gibi)

- **Lueur** (Forever, 330 bin indirme, 1 gün önce güncellendi): maden, bitki, şamandıra, sandık ve görev nesnesine 10 stilden biriyle ışık; tür başına renk ve stil, önizleme, savaşta ve zindanda gizle, kullanılamazsa gri, adla yoksay. **Yöntem:** oyunun yumuşak etkileşim hedefi (`SoftTargetInteract`, menzil en çok 15 m, yay) ve nesne nameplate'leri (`nameplateGameObjectMaxDistance`); bu ayarları geçici değiştirip geri veriyor. **Sınır:** aynı anda **tek nesne**, önündeki. Ceset desteklemiyor.
- Benzerleri: Sparkles (Forever), Interact Glow, NodeSight Sparkles, FallenGlow.
- Bizde zaten aynı yöntemle **deri yüzülebilir ceset işareti** var (P31).
- **Öneri:** "Işıltılar" kartı: maden, bitki, görev nesnesi, deri yüzülecek ceset, sandık (varsayılan kapalı), şamandıra; her biri ayrı anahtar, renk ve stil (Aura, Işın, Kıvılcım), canlı önizleme, savaşta gizle, becerin yetmiyorsa gri. **İyi komşuluk:** Lueur ya da Sparkles yüklüyse aynı CVar'lar için yarışılmaz: kartta sarı bant ve `Bunu kapat`; ceset işareti (Lueur'da yok) açık kalabilir.
- Dürüst not: bu alanda Lueur çok güçlü. Değerimiz tek pakette olmak ve ceset desteği.

### 10.8 En kârlı tarifler

- CraftProfit Forever satırlarda kâr ve "kâra göre sırala"; Auctionator Profit; TSM Crafting raporları; Artisan Nexus "Craft Briefing".
- **Öneri:** her meslekte **Kâr** sekmesi: bildiğin (ve istersen öğrenebileceğin) tarifler kâra göre; maliyet, satış, kâr ve yüzde; müzayededeki adet; satış verisi yoksa satıcı fiyatı. Satıra tıkla: maliyet dökümü (her malzemenin kaynağı: müzayede / satıcı / yapım). Satırdan tek tıkla kuyruğa ekle. "Günde kaç satılır" Auctionator'da yok; Nestie kendi taramalarından tahmin edebilir (sonraki adım).

### 10.9 Toplu enchant (aynı eşyaya onaysız)

- Kullanıcının makrosu: `/cast Enchant …` + `/use <yuva>` + `/click StaticPopup1Button1` ("eskisinin yerine geçsin mi?" penceresinin Evet'i). `ReplaceEnchant()` 2.4'ten beri korumalı; `/click` ile pencerenin düğmesine basmak bir tuş basışı içinde çalışıyor (Wrath ve BFA'da çalıştığı raporlanmış). Vellum (parşömen) kullananlar onay penceresini hiç görmüyor.
- **EasyEnchant** (Classic): meslek penceresinin yanında panel; hedef eşya bırakılır, `Enchant` düğmesine art arda basılır, onay sadece o düğmeyle kendiliğinden geçilir; makro oluşturur, tuş atanır.
- Forever'da `C_TradeSkillUI.CraftEnchant(tarif, adet, malzemeler, hedefEşya)` de var: bir çağrıda birden çok basış yapıp yapmadığı ve onay penceresini nasıl gösterdiği doğrulanacak.
- **Öneri:** panelde enchant ve hedef eşya; büyük `Enchant bas` düğmesi (güvenli eylem düğmesi, snippet'siz makro metni: enchant + hedef + onay düğmesine tık); her basış bir enchant; sayaç (kalan, yapılan, beceri); tuş atanabilir; malzeme ya da beceri bitince durur. Onay sadece bu düğmeden gelen basışta geçilir; normal enchant'lar etkilenmez. Her basış bir oyuncu basışıdır.

### 10.10 Varsayılan dil İngilizce

- İlk açılışta dil sorulmaz; addon **İngilizce** başlar. Türkçe: Ayarlar → Genel → Dil (anında değişir, bugünkü gibi). İlk kurulumun "Neyle uğraşıyorsun?" adımı kalır.
- CurseForge açıklaması İngilizce önce; Türkçe ikinci.

### 10.11 Doğrulanacaklar (01'e V-satırı olarak)

| Konu | Soru |
|---|---|
| Toplu craft | `C_TradeSkillUI.CraftRecipe(id, 20)` bir tıkla 20 yapıyor mu; oyunun penceresinde adet kutusu ve Create All var mı |
| Toplu enchant | `CraftEnchant(id, n, nil, ItemLocation)` n basış yapıyor mu; eşyada enchant varken `REPLACE_ENCHANT` ve `StaticPopup` adı; güvenli makro düğmesinde `/click StaticPopup1Button1` aynı basışta onaylıyor mu |
| Disenchant | Snippet'siz güvenli düğme: `type = macro`, `macrotext = /cast Disenchant\n/use <çanta> <yuva>`; Alt + tık; savaşta kilit |
| Işıltılar | Nesne nameplate'leri (`nameplateGameObjectMaxDistance`) Forever'da; bitki, maden ve görev nesnesini imleç dokusuyla ayırmak (ceset işaretindeki yöntem) |
| Ses | `Sound_ListenerAtCharacter` var mı; olta atma sesinin dosya ID'leri; `MuteSoundFile` Forever'da |
| Satıcı fiyatı | `GetMerchantItemInfo` sınırsız stokta `numAvailable = -1` mi |

## 11. Üçüncü tur kararları (2026-11-12)

| # | Konu | Karar |
|---|---|---|
| 1 | Bugün / Yapılacaklar sayfası | **Yapılmıyor.** Pencere son açılan meslekle açılır. Dikkat isteyen şey bulunduğu yerde görünür: rütbe sınırı meslek sayfasının başında bir bant ("Sınırdasın · Expert'i öğren · Yol tarifi") ve kenar çubuğunda sarı nokta; hazır bekleme süresi Karakterler'de rozet ve bir kez bildirim; eksik malzeme Alışveriş sekmesinde |
| 2 | 300'e rehber | Tartışılıyor: §11.1 |
| 3 | Maliyet (satıcı fiyatı dahil) | Onaylandı (§10.3) |
| 4 | Toplu craft | Onaylandı; **TSM gibi karmaşık değil**: kuyruk bir liste ve tek büyük düğme. Grup, operasyon, kural yok |
| 5 | Disenchant | Onaylandı (§10.5) |
| 6 | Ses güçlendirici | Şimdilik değişiklik yok; araştırma §11.2 |
| 7 | Işıltılar | Onaylandı (§10.7) |
| 8 | Kâr sekmesi | Onaylandı (§10.8) |
| 9 | Toplu enchant | Onaylandı; doğrulanacak yollar Ayarlar → **Deneysel** bölümünde anahtar olarak; oyuncu dener, sonucu bildirir, sonraki sürümde deneysel bölüm kalkar |
| 10 | Dil | İlk açılışta sorulur, **English seçili gelir**; Türkçe isteğe bağlı |
| — | Yayın | **Yeni addon**, yeni repo. Oyunda denemek için erken bir test sürümü (§11.4) |
| — | Ad | CraftNest beğenilmedi; "CraftMate" tarzı adlar (§11.3) |

### 11.1 Rehber: wow-professions tarzı

wow-professions.com'un rehberleri: meslek başına **baştan bütün malzeme listesi**, sonra beceri aralıkları ("1–50: Bolt of Linen Cloth ×…"), her aralıkta neyi kaç kez yapacağın, eğitmen ve tarif satıcısı notları, "şunu müzayededen al / şurada topla" ipuçları. Değeri: deneyimli birinin **pratikte en kolay ve en etkili** seçimleri (bulması zor tarifleri, nadir malzemeyi, pahalı adımları atlıyor; satılabilir ara ürünleri tercih ediyor).

Üç yol:

| | A · Elle yazılmış (wow-professions gibi) | B · Tamamen hesaplanmış | C · Karma (öneri) |
|---|---|---|---|
| Kalite | En "insani" seçimler | Kâğıt üzerinde en ucuz, bazen tuhaf seçimler | İnsan seçimi + canlı hesap |
| Güncellik | Forever'a göre elle düzeltilmeli | Fiyatlara ve Forever verisine göre kendiliğinden | Omurga sabit, sayılar ve alternatifler canlı |
| Emek | 12 meslek × fraksiyon yazımı | Motor zaten var | Rehber verisi + motor |

**C · Karma öneri:**
- Her meslek için bir **rehber omurgası** (`Data/Guides/<Meslek>.lua`): beceri aralıkları ve her aralığın önerilen tarifi, kısa bir "neden" notu, eğitmen ve tarif satıcısı adımları, toplama meslekleri için bölgeler. Kendi metnimiz; başka sitelerin metni kopyalanmaz (tarif seçimi gibi oyun gerçekleri ortak bilgidir).
- **Motor** omurgayı senin durumuna uygular: bulunduğun beceriden başlar, çantadaki ve bankadaki malzemeyi düşer, yapım sayılarını puan olasılığıyla hesaplar, maliyeti en ucuz kaynaktan (satıcı / müzayede / yapım) sayar.
- **Alternatif ipucu:** motor bir adımda belirgin daha ucuz bir yol bulursa adımın altında küçük bir not: "Şu an X yerine Y %40 ucuz · değiştir". Varsayılan her zaman omurga.
- **Ekran:** üstte "Rehber · Alışveriş listesi" sekmeleri; alışveriş listesi baştan bütün yolun malzemesi (wow-professions'ın ilk tablosu gibi), sende olanlar işaretli, eksikler Auctionator'a gönderilebilir. Rehber aralıklar halinde; bulunduğun aralık açık ve büyük, her adımın tek eylemi (`N tanesini yap` → kuyruk, `Git` → rota).
- Omurgaları ilk olarak oyun verisinden (`Data/Recipes`: renk aralıkları, eğitmen, tarif kaynağı) ve bilinen topluluk yollarından ben hazırlarım; oyuncu oyunda dener, düzeltiriz. Forever'a özgü farklar (sınıra gelmeden rütbe öğrenmek gibi) motorla yakalanır.

Tartışılacaklar: hangi mesleklerle başlanır (öneri: Terzilik, Madencilik, Bitki toplama, Deri yüzme, Aşçılık, İlk yardım, Balıkçılık; sonra diğerleri); toplama yolu bölge önerisi mi, adım adım rota mı; satılabilir ara ürün tercihi (malzemenin bir kısmını geri kazandıran adımlar).

### 11.2 Ses: Forever Fishing ve Fishing Buddy

- **Forever Fishing** (Forever, 343 bin indirme, kaynağı incelendi `Core.lua`, `AudioCompatibility.lua`): "Focus Splash Sound" bizimle **aynı yöntem**: `Sound_SFXVolume` en az 0,9; müzik ve ortam oyuncunun seçtiği düzeyde (varsayılan 0); diyalog 0; ana ses oyuncunun ayarı; arka planda ses açık; balık bitince eski değerler (geri dönüşü üç kez dener). Başka oyuncuların şamandırası için bir şey yapmıyor. Ek olarak: yakalama, kaçırma ve "yeniden at" için sesli uyarılar; diğer balık addonlarıyla (The Fishing Log, FishFry) aynı ayarlar için yarışmamak üzere küçük bir API ile sahipliği devralıyor.
- **Fishing Buddy** (Retail; Forever sürümü yok): olta takılınca müziği ve diğer sesleri kısıp şamandırayı öne çıkarıyor: yine aynı yöntem.
- **Sonuç:** kimse başkalarının şamandıra sesini ayıramıyor (aynı ses dosyası). Bizim yöntemimiz sektördeki ile aynı. İleride alınabilecek iki fikir: diğer balık addonlarıyla ses ayarı sahipliğini paylaşmak (iyi komşuluk) ve isteğe bağlı sesli uyarılar.

### 11.3 Ad önerileri ("CraftMate" tarzı)

CurseForge'da adres (slug) ve aramayla bakıldı (2026-11-12); hepsinde proje bulunamadı. Yayından önce WoWInterface ve Wago'da da bakılmalı.

| Ad | Not |
|---|---|
| **CraftMate** | Kullanıcının sevdiği; GatherMate kalıbı tanıdık, ne yaptığını söylüyor. GatherMate ile ilgili sanılabilir (hafif risk) |
| **CraftPilot** | Rehber ve yol bulma vurgusu: "mesleğinde sana yol gösteren" |
| **CraftBuddy** | Fishing Buddy kalıbı, sıcak, kolay |
| **TradeMate** | "Trade skill" arkadaşı; biraz genel ("trade" = takas da) |
| **SkillMate** | Beceri kasma vurgusu; "skill" sınıf yeteneği de olabilir |
| **ForgeMate** | Akılda kalıcı; demircilikle sınırlı algılanabilir |
| **CraftPal** | Kısa, sevimli |

Alınmış/çok yakın: Craftie, Tradies, TradeCraft, Mastercraft, Craftwise, Craftable, CraftReady, Craftpad, GatherMate2.

### 11.4 İlk test sürümü (öneri)

Amaç: riskli API'leri oyunda **önce** doğrulamak, sonra yeni arayüzü onların üstüne kurmak.

- **İçerik:** yeni ad ve klasör; çıkarılan modüller (Tehdit, Savaş Yazısı, Arayüz, Görevler, Ekipman, Bufflar; takip hatırlatıcısı kalır) yok; mevcut meslek, balık, oturum, rehber, ceset işareti, navigasyon, kolaylıklar, bilgi çubuğu çalışır; ilk açılışta dil sorusu, English seçili.
- **Ayarlar → Deneysel** (1.0.0'da kaldırıldı; denenen çağrılar Kuyruk, rehberin Enchant düğmesi, Disenchant penceresi ve fiyat servisinde): her biri ayrı anahtar, varsayılan kapalı: toplu craft (`CraftRecipe` adetle), toplu enchant (A: güvenli makro düğmesi + onay penceresine tık; B: `CraftEnchant` adetle), çantada Alt + tık disenchant, satıcı fiyatı okuma. `/<komut> debug experiments` sonuçları kopyalanabilir bir pencerede verir; oyuncu sonucu yazar.
- **Dağıtım:** GitHub release zip'i (CurseForge projesi gerekmez); CurseForge projesi açılınca TOC'a proje ID'si.
- Yeni arayüz (kenar çubuğu, meslek sayfaları, rehber, Kâr, kuyruk, Disenchant penceresi, Işıltılar) 0.2'den itibaren.

## 12. Dördüncü tur (2026-11-12): rehberler, rota çizgisi, balık uyarıları

### 12.1 wow-professions'un Forever rehberleri (incelendi)

`wow-professions.com/forever` altında 16 sayfa: Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Mining, Herbalism, Skinning, Fishing, Cooking, First Aid, Fishing + Cooking (birlikte), **Lockpicking**, **Camping** ve Merchant's Favor (itibar). Hepsi aynı kalıpta (metin onların; bizim rehberimiz kendi metnimizle, aynı türden bilgiyi verir):

| Bölüm | Ne var | Bizde karşılığı |
|---|---|---|
| Alışveriş listesi | Rütbe aralığı başına toplam malzeme; "alternatif (daha ucuzsa)" sütunu | Rehber → Alışveriş listesi sekmesi; alternatif = motorun ucuz yol notu |
| Eğitmenler | Fraksiyon başına başkentler ve başlangıç bölgeleri (Skyborne / Zephras Isle dahil), "bu bölgede yok, şuraya git" | Eğitmen adımında en yakın eğitmen + `Git`; veri: CMaNGOS + Forever'a özgü eklemeler |
| Rütbe adımları | "Journeyman'ı öğren: beceri 50 + seviye 10", eğitmen adları | Öğren adımı |
| Beceri aralıkları | "30–55: 28× Linen Belt (malzeme)"; pratik notlar ("bolt'ları sakla, kemerlerde lazım", "75'i geçince Journeyman olmadan puan gelmez, AFK kalma") | Yap adımı + kısa not |
| Toplama | Bölge rotaları aralık başına (Mining "Best Routes"), minimapte takip, **beceri bonusları** (Enchant Gloves – Mining +2/+5, Goblin Mining Helmet +5, Miner's Cape), "müzayededen cevher alıp eritmeyle 105'e atla" | Topla adımı + rota çizgisi (§12.2); bonus ipucu; "satın alıp erit" seçeneği |
| Enchanting | **Forever'da çalışan makro:** `/run ProfessionsFrame.CraftingPage.CreateButton:Click()` + `/run StaticPopup1Button1:Click()`; hedef eşya "optional target slot"a konur | Toplu enchant deneyinin B yöntemi bu (§12.4) |
| Lockpicking | Beceri sınırı = 5 × seviye; aralık başına en iyi kilit yerleri | Haydut için rehber (yer adımları) |
| Camping | Kamp ateşi kiti (Cooking ile gelir; 1 Simple Wood), meslek başına kamp eşyası, 1 sa bekleme, ateşin kapasitesi 3/5/10, büyük kitler Blueprint ile; tezgâhlar (Tanning Rack, Loom) | Bekleme süreleri listesine kamp eşyası; Aşçılık rehberinde kamp kiti adımı |

**Forever'a özgü öğrendiklerimiz** (01'e V-satırı): Skyborne ırkı ve Zephras Isle eğitmenleri; rütbe öğrenme şartları (ör. Journeyman: beceri 50 + seviye 10); Camping sistemi; Lockpicking sınırı 5 × seviye; Apprentice'in seviye şartı yok.

**Kapsam kararı:** bütün Forever meslekleri: 9 ana meslek (Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Mining, Herbalism, Skinning), Cooking, First Aid, Fishing, Lockpicking (haydut) ve Camping (bekleme ve kit yardımcısı). Rehber omurgaları bu sırayla yazılır, her biri oyunda denenir.

### 12.2 Toplama rotası ve minimapte çizgi

- Toplama mesleklerinde aralık başına **bölge ve rota**: düğüm noktalarından (CMaNGOS `gameobject` + Forever verisi) bir halka rota hesaplanır (en yakın komşu + 2-opt), yoğun kümeleri dolaşır.
- **Çizim:** dünya haritasında rota çizgisi ve noktalar; **minimapte ince, yarı saydam bir çizgi** (Routes addonunun GatherMate ile yaptığı gibi): minimap üstüne bizim katmanımız, `Line` dokuları; minimap dönüyorsa dönüşe göre. Oyuncu rotadan çıkınca çizgi soluklaşır, sıradaki noktaya küçük bir ok.
- Toplama noktası hafızası açıksa (varsayılan kapalı) rota senin bulduğun noktalarla da güçlenir.

### 12.3 "Satarak geri kazanma" sorusu (açıklama)

Beceri kasarken bazı tariflerin ürünü satılabilir: satıcıya ya da müzayedeye. Örnek: iki tarif aynı puanı veriyor; A'nın malzemesi 10s ama ürünü çöp (satıcı 1s veriyor); B'nin malzemesi 14s ama ürünü müzayedede 9s'e satılıyor. Sadece malzeme maliyetine bakan rehber A'yı seçer; **net maliyete** (malzeme − satıştan dönen) bakan rehber B'yi seçer: B'nin net maliyeti 5s, A'nınki 9s.

Soru: rehber net maliyete göre mi seçsin ve "bunları sat" desin mi? Öneri: **evet, ama sadece satıcıya satılan değer kesin sayılır**; müzayede satışı belirsiz (satılmayabilir) olduğu için ayrı bir anahtar: "Müzayede satışını hesaba kat" (varsayılan kapalı). Adımda küçük not: "Ürünleri sat: ≈ 4s geri".

### 12.4 Balık: sesli uyarılar ve Forever Fishing'den fikirler

Forever Fishing'in kodu ve geliştirme notları incelendi. Öne çıkanlar ve önerimiz:

| Forever Fishing | Bizde |
|---|---|
| **Sesli uyarılar:** "Yakalandı", "Kaçtı / balık takılmamıştı", "Yeniden at" (boşta kalınca, süre ayarlı), "Menzil dışı"; erkek / kadın ses paketleri, ses düzeyi ayrı | **Ekle.** Yakalama: balık yağma penceresi (`IsFishingLoot`). Kaçış: oyunun hata mesajı (`UI_ERROR_MESSAGE`: balık kaçtı / takılmadı). Ses: önce oyunun kendi ses kitleri (`PlaySound`), metin okuma (`C_VoiceChat.SpeakText`, doğrulanacak) ile iki dilde konuşan uyarı seçeneği; ses dosyası paketlemeden |
| Catch Recap: yakalanan eşyalar 5 sn küçük bir kartta | **Ekle:** oturum kartında son yakalanan kısa süre parlar (ayrı pencere yok) |
| Quick Recast: atışı bırakıp yeniden at (havuza denk getirmek için) | **Ekle:** balık tuşu + Ctrl |
| Auto Equip / Restore Gear: olta, şapka, eldiven takar; bitince geri | **Ekle** (ayar, varsayılan kapalı): Equipment Manager seti ya da tek tık "balık takımı" |
| Hide Blizzard UI While Fishing | Ekleme (kapsam dışı) |
| Kamera ile şamandıra bulma, gamepad modu, başarımlar, Catch Journal, etkinlik takvimi | Ekleme (ağır; Forever Fishing iyi yapıyor) |
| Diğer balık addonlarıyla ses sahipliği devri | **Ekle:** Forever Fishing yüklüyse ses güçlendirici kendini kapatır, kartta bant |

Not: Forever Fishing (343 bin indirme) balıkta çok güçlü; bizim balık tarafımız sade kalır, meslek bütünlüğü içinde.

### 12.5 Ad: ProfessionBuddy

- CurseForge'da **iki proje** zaten bu adla: Retail'de alt karakter meslek takibi (`proffesionbuddy`) ve TBC Classic'te meslek penceresi (`professionbuddy`).
- Daha önemlisi: **ProfessionBuddy, Honorbuddy botunun meslek kasma eklentisinin adı**; Blizzard'ın dava açıp kapattırdığı bot ekosistemi. Oyuncuların bir kısmı adı botla ilişkilendirir; CurseForge incelemesinde de soru işareti yaratabilir.
- **Öneri: kullanma.** "Buddy" kalıbı istenirse CraftBuddy boş ve bu çağrışımı taşımıyor.
