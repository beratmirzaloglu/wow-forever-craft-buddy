# 08 · Yol Haritası ve Görevler (CraftBuddy)

> **Nasıl kullanılır:** Sıradaki `[ ]` görevi al, bağımlılıklarına bak. Bitince `[x]` (oyunda doğrulanmadıysa `[~]`) yap ve commit'e görev ID'sini yaz (`feat(guide): C3-2 …`).
> Nestie dönemi görevleri (P0 … P38) `beratmirzaloglu/nestie-wow-forever-addon` reposundaki 08'de duruyor.
> Plan ve gerekçeler: [26-V4-PROFESSIONS-PLAN.md](26-V4-PROFESSIONS-PLAN.md). Görsel hedef: [ui-mockup-v4.html](ui-mockup-v4.html).
>
> **Kullanıcı kararı (2026-11-12):** ilk oyun içi test paketi **her şeyi** içerir: yeni tasarım ve aşağıdaki bütün özellikler. Oyunda doğrulanmamış çağrılar (toplu craft, onaysız enchant, ışıltılar…) çalışmazsa sessizce geri çekilir. Ayarlar → Deneysel'deki test penceresi bunları ayrıca deniyordu; 1.0.0'da kaldırıldı (C0-7).

## C0 · Temel (yapıldı)

| Durum | ID | Görev |
|---|---|---|
| [x] | C0-1 | Nestie 3.7.1 kodu içe alındı; Görevler, Tehdit, Savaş Yazısı, Arayüz, Ekipman, Bufflar çıkarıldı; takip hatırlatıcısı Meslekler'e taşındı |
| [x] | C0-2 | Kullanılmayan kod, sözlük anahtarları ve fontlar silindi |
| [x] | C0-3 | Ad CraftBuddy; TOC, SavedVariables, komutlar, metinler, dokümanlar |
| [x] | C0-4 | İlk açılışta dil: English varsayılan, Türkçe seçenek |
| [x] | C0-5 | Deneysel test penceresi (V139–V142) |
| [x] | C0-6 | Veri hattı CI: runner'ın mysql-server güncellemesi sorunu |
| [x] | C0-7 | 1.0.0: deneysel test penceresi (Ayarlar → Deneysel, `/craftbuddy lab`) kaldırıldı; denediği çağrılar asıl özelliklerde yaşıyor |
| [x] | C0-8 | İlk kurulumda hazır: kullanıcının seçtiği varsayılanlar, mesleğe bağlı anahtarlar, karşılamada Klasik görünüm ve "Ne yapıyorsun?" adımının kalkması; Katmanlar kaldırıldı (ADR-092) |
| [x] | C0-9 | Profiller: Default, yeni, kopyala, sil, sıfırla, karakter başına; Kolaylıklar'ın karaktere özel ayarı profile taşındı (ADR-093) |

## C1 · Yeni tasarım ve kabuk

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [x] | C1-1 | Tasarım token'ları (renk, köşe, yazı), meslek renkleri, yeni yuvarlak dokular | — |
| [x] | C1-2 | Uygulama ikonu C (gülen örs): TOC, minimap butonu, kenar çubuğu | — |
| [~] | C1-3 | Kabuk: kenar çubuğunda marka + arama; MESLEKLERİM (karakterin meslekleri, beceri çubuğu); GENEL; altta Ayarlar ve Destek. Genel bakış yok; pencere son sayfayla açılır | C1-1 |
| [~] | C1-4 | Meslek sayfası: başlık (ikon, ad, rütbe, rütbe çizgili beceri çubuğu, sınırda bant) ve mesleğe göre sekmeler | C1-3 |
| [~] | C1-5 | Ayarlar → Özellikler: bütün anahtarlar gruplu, "n/m açık · hiçbir şey çalışmıyor" durumu, grup başına "Hepsini aç" | C1-3 |
| [~] | C1-6 | İlk kurulum 2. adım: "Neyle uğraşıyorsun?" (Toplama, Zanaat, Balıkçılık, Yol bulma) | C1-5 |
| [~] | C1-7 | İki tema: Modern ve Klasik (oyunun kendi çerçeveleri, renkleri, fontu; `UI/Widgets/Skin.lua`); ilk kurulumda dilden sonra tema adımı, Ayarlar satırı, `/craftbuddy theme`, `/reload` olmadan geçiş (ADR-081, kullanıcı isteği 2026-11-15). Oyun içi: 09 §0 9z38 | C1-6 |

## C2 · Meslek verisi ve fiyatlar

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C2-1 | Bilinen tarifler karakter başına saklanır (meslek penceresi açıldığında); beceri ve rütbe bütün karakterler için | — |
| [~] | C2-2 | Satıcı fiyatları: elle tutulan sınırsız satıcı malzemeleri tablosu + açılan satıcıdan öğrenilen fiyatlar; en ucuz kaynak (satıcı / müzayede / yapım) | — |
| [~] | C2-3 | Rehber omurgaları (`Data/Guides`): her Forever mesleği için aralıklar, tarifler, öğren / satın al / topla adımları; kendi metnimiz | C2-1 |

## C3 · Zanaat

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C3-1 | Rehber sekmesi: omurga + canlı hesap (bulunduğun beceri, sende olan, yapım sayısı, maliyet); Sıradaki büyük kart; satıcıya satış geri dönüşü | C2-3 |
| [~] | C3-2 | Alışveriş listesi: bütün yolun malzemesi, çanta + banka + alt'lar düşülür; Auctionator'a gönder | C3-1 |
| [~] | C3-3 | Kâr sekmesi: bilinen tarifler kâra göre; maliyet dökümü tooltip'i | C2-2 |
| [~] | C3-4 | Kuyruk: her yerden ekle; meslek penceresi panelinde tek düğme, bir tık bir satır | C2-1 |
| [~] | C3-5 | Meslek penceresi paneli yeni tasarımda: Sıradaki · Alışveriş · Kuyruk · Yükseltme | C3-1, C3-4 |
| [~] | C3-6 | Malzeme ve tarif tooltip'leri (rehberde kaç gerekli, kim biliyor; yeşil–mor ekipmanda ortalama disenchant değeri, kullanıcı isteği 2026-11-13; değer satırının kendi anahtarı `professions.disenchantTip`, varsayılan kapalı, Enchanting'i olmayan karakterde de, kullanıcı isteği 2026-11-14); barın ihtiyacı eritildiği cevherde de: "900 tane daha Copper Bar gerekli · bundan 900 tane erit", Madencilik'in eritme tarifleriyle iki adıma kadar (`Tooltips.AddSmelting`, kullanıcı isteği 2026-11-14) | C2-1, C3-2 |
| [x] | C3-7 | Enchant düğmesi (güvenli makro düğmesi, kendi tuşu; toplu enchant mümkün değil, 2026-11-13) | — |
| [~] | C3-8 | Disenchant penceresi (sıradakini boz, boz/sat önerisi) | C2-2 |
| [~] | C3-9 | Görevle açılan uzmanlıklar rehberde ve Eksik tarifler'de: Zırh / Silah Demircisi, Çekiç / Balta / Kılıç Ustası, Gnom / Goblin Mühendisliği, Ejderha Pulu / Elemental / Kabile Deri İşçiliği; seçenek başına görev veren ve yol (kullanıcı isteği 2026-11-24; oyunda denenecek, V159) | C3-1 |

## C4 · Toplama ve balık

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C4-1 | Oturumlar bölgeyi kaydeder; Analiz sekmesi (bölge başına saatlik) | — |
| [~] | C4-2 | Toplama noktası hafızası (varsayılan kapalı), minimap noktaları | — |
| [~] | C4-3 | Işıltılar: maden, bitki, görev nesnesi, ceset, sandık; Lueur/Sparkles yüklüyse yarışma yok. 2026-11-24: Kolaylıklar'a taşındı, görev nesneleri oyundan öğrenilir (ADR-096, V157) | — |
| [~] | C4-4 | Balık: yakalandı / kaçtı / yeniden at sesli uyarıları, hızlı yeniden atış, Forever Fishing'e ses sahipliği | — |

## C5 · Karakterler, yol, bilgi çubuğu

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C5-1 | Karakterler sayfası: meslekler ve bekleme süreleri; hazır olunca bir kez bildirim | C2-1 |
| [~] | C5-2 | Rütbe sınırı hatırlatıcısı (meslek sayfasında bant, kenar çubuğunda nokta) | C1-4 |
| [~] | C5-3 | Ara veya git paleti: meslek eğitmenleri, tarif satıcıları, bölgeler, ayarlar; Enter rota | C2-3 |
| [~] | C5-4 | Bilgi çubuğu: meslek, oturum, bekleme, alışveriş öğeleri; LibDataBroker | C3-2, C5-1 |

## C7 · Katmanlar (docs/27, ADR-082) — kaldırıldı (ADR-092)

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C7-1 | `Services/Layers`: NPC GUID'inden katman (iki NPC onayı, bölge anahtarı, numara), `Acquire`/`Release` | — |
| [~] | C7-2 | Paylaşım: lonca, arkadaşlar ve Battle.net arkadaşlarıyla addon mesajı (merhaba, güncelleme, tazeleme, hız sınırı) | C7-1 |
| [~] | C7-3 | Sayfa (SOSYAL › Katmanlar), oyuncu tooltip'i, katman değişti bildirimi | C7-2 |
| [~] | C7-4 | Bilgi çubuğunda Katman öğesi (varsayılan kapalı) | C7-1 |
| [~] | C7-5 | Hızlı menü: `Katman değiştir ▸ xyz - Katman 3`; davet iste, kabul et, katman değişince gruptan ayrıl; ev sahibi otomatik davet | C7-2 |
| [ ] | C7-6 | Oyunda doğrulama: V145–V150, 09 §0 9z39 | C7-1 … C7-5 |

## C8 · Kolaylıklar

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C8-1 | Oyun çubukları kartı (Kolaylıklar › Oyun): duruş, pet, çanta çubuğu, mikro menü, XP çubuğu, görev takipçisi, minimap düğmeleri; her biri Görünür / Fare üstünde / Savaşta gizli / Gizli. Nestie'nin Arayüz kodu geri geldi; oyun alpha'yı kendisi geri açınca "fare üstünde" çubuğun açık kalması düzeldi (ADR-084, kullanıcı isteği 2026-11-15). Oyun içi: 09 §0 9z3 | — |

## C9 · 4.0 sayfa yapısı (ADR-095)

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [~] | C9-1 | Meslek sayfası: aynı birkaç sekme (Yol · Liste · Kâr; Balıkçılık Yol · Balıklar · Oturumlar), parça seçici, ayarlar ⚙ panelinde, Balıkçılık Şimdi kartı | — |
| [~] | C9-2 | Bugün sayfası ve `NextStep`; hızlı menüde sıradaki adım | C9-1 |
| [~] | C9-3 | Karşılama 3. adım (açık olanlar), Kolaylıklar sekme adları, Ayarlar 3 sekme, tooltip imzası | — |
| [ ] | C9-4 | Haritada bir kerelik ipucu; Bugün'de oturum sayaçları; bilgi çubuğunu çubuktan düzenleme | C9-2 |
| [ ] | C9-5 | Oyunda doğrulama (Modern ve Klasik), alpha geri bildirimi | C9-1 … C9-3 |

## C6 · Test paketi

| Durum | ID | Görev | Bağımlı |
|---|---|---|---|
| [ ] | C6-1 | Bütün testler yeşil, test listesi, zip | hepsi |
