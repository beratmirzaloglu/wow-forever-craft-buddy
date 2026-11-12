# 00 · Vizyon ve Kapsam

## Tek cümle

**CraftBuddy**, WoW Forever oyuncusunun günlük küçük işlerini (tamir, çöp satışı, görev, buff, balık, tehdit, ekipman) sessizce halleden, sade, şık ve **hafif** bir yardımcı addon'dur.

İsim, *nest* (yuva) kelimesinden gelir: işe yarayan küçük araçların toplandığı tek bir yuva.

## İlkeler

1. **Az ama mükemmel.** Her özellik, var olan Blizzard UI'ı ile çatışmadan ve göze batmadan çalışır.
2. **Başkası daha iyi yapıyorsa yapma (3.0, ADR-060).** Bir işi iyi yapan yaygın bir addon varsa CraftBuddy onu tekrar yazmaz: NPC'lerin yeri için Questie, haritalar için OpenMap, müzayede için Auctionator, zindanlar için oyunun Dungeon Journal'ı. CraftBuddy onlarla yan yana sorunsuz çalışır.
3. **Bağlama duyarlı.** Karakterin class'ı, seviyesi, fraksiyonu, bildiği yetenekler ve meslekleri dikkate alınır. Alakasız hiçbir şey gösterilmez.
4. **Modüler.** Her özellik bağımsız bir modüldür; kullanıcı istemediğini kapatır, geliştirici yenisini ekler.
5. **Dayanıklı ve hafif.** Forever yeni bir istemci; API'ler değişebilir. CraftBuddy özellik algılama ile çalışır, bir şey eksikse sessizce geri çekilir, asla Lua hatası fırlatmaz. Bir özellik sadece açıkken çalışır; büyük veri ilk ihtiyaçta yüklenir.

## Kaldırılanlar (3.0, ADR-060)

1.x ve 2.x'teki şu özellikler 3.0'da çıkarıldı; kullanıcı hikayeleri (S1–S14) ve spesifikasyonları git geçmişinde durur:

- **Silah Eğitmenleri** ve **Hizmet Bulucu** (en yakın class trainer, tamirci, yiyecek, meslek eğitmeni), dürbün (tracking) menüsündeki bölüm, minimap ve dünya haritasındaki NPC pin'leri, Collector (öğrenme modu). Yerine: Questie.
- **Zindan Rehberi.** Yerine: oyunun Dungeon Journal'ı.
- **Dikişsiz dünya haritası**, harita katmanları ve araçları. Yerine: OpenMap. (Haritada Shift + sağ tıkla yol tarifi kaldı.)
- **Müzayede** penceresi, taramalar, fiyat defteri, meslekte maliyet ve kâr. Yerine: Auctionator (CraftBuddy onun fiyatlarını okur).
- **Eğitim listesi** (What's Training?).
- **Posta kutusunda Hepsini al** (3.0.0'dan sonra, ADR-062). Yerine: oyunun kendi `Open All` düğmesi veya bir posta addonu.

## Kullanıcı hikayeleri

### Özellik 3: Kolaylıklar (P11, sonradan eklendi; bkz. `13-FEATURE-CONVENIENCES.md`)
- **S19–S24.** Otomatik tamir (lonca önce / sadece lonca / kendi param), çöp (gri) eşyaları otomatik satma, "asla satma" ve "her zaman sat" listeleri, geri alınabilir 12 eşya sınırı, Shift ile o ziyareti atlama. Hepsi **Kolaylıklar** sayfasında aç/kapat.

### Navigasyon (P11, sonradan eklendi; bkz. `14-FEATURE-NAVIGATION.md`)
- **S25.** TomTom kurmadan da, waypoint kurulunca ekranda hedefe dönen bir ok ve kalan mesafeyi görmek istiyorum.

### Özellik 4–7 (P12, sonradan eklendi, 2026-10-20)
- **Görevler** (`15-FEATURE-QUESTS.md`, S26–S30): otomatik kabul ve teslim (çok ödüllüde seçim oyuncunun), nameplate'te görev hedefi işareti ve kalan sayı.
- **Bilgi çubuğu** (`16-FEATURE-INFOBAR.md`, S31–S34): taşınabilir çubukta koordinat, para, dayanıklılık, ping, FPS; öğeler ve sıra ayarlanır.
- **Yetenekler · Eksik bufflar** (`17-FEATURE-SKILLS.md`, S35–S39, S35b–S35c): kendi, grup, silah ve elle eklenen bufflar ile takip yetenekleri (Find Herbs …) eksikken ekranın ortasında ikon; savaşta atılan buff hemen düşer.
- **Hızlı yağma** (`13-FEATURE-CONVENIENCES.md` §Hızlı yağma, S40): Kolaylıklar'da.

### Genel
- **S15.** Ana pencereyi `/craftbuddy`, minimap butonu veya kısayol tuşu ile açabilmeliyim.
- **S16.** Addon **baştan sona Türkçe ve İngilizce** olmalı: pencere, menüler, tooltip'ler, ayarlar, sohbet mesajları, kısayol isimleri. İlk girişte dilimi seçebilmeli, sonra ayarlardan `/reload` olmadan değiştirebilmeliyim.
- **S16b.** Türkçe arayüzde oyun terimlerini (silah, meslek, sınıf, rütbe) ister Türkçe ister oyundaki orijinal İngilizce adlarıyla görebilmeliyim.
- **S17.** Zindandayken (konum alınamıyorsa) addon hata vermemeli; durumu nazikçe belirtmeli.
- **S18.** CraftBuddy, kullandığım popüler addonlarla (Questie, TomTom, ElvUI, minimap ve buton addonları…) birlikte **hatasız** çalışmalı; ne kendisi hata vermeli ne de diğerlerini bozmalı. Sorun olursa tek bir entegrasyonu kapatabilmeliyim (bkz. `12-COMPATIBILITY.md`).

## Kapsam (3.0)

| Dahil | Hariç |
|---|---|
| Kolaylıklar: otomatik tamir, çöp satışı, hızlı yağma, sosyal yanıtlar, satıcıda en iyi yiyecek *(P11, P12, P22)* | NPC bulucu, dürbün menüsü, NPC pin'leri *(Questie)* |
| Görevler: otomatik kabul/teslim, nameplate görev işareti, ödül oku *(P12, P13)* | Zindan Rehberi *(Dungeon Journal)* |
| Meslekler: tek tuşla balık, ses güçlendirici, toplama oturumu, nerede tutulur, beceri rehberi *(P20, P21)* | Dikişsiz harita ve katmanlar *(OpenMap)* |
| Ekipman danışmanı *(P15)*, eksik buff ve takip yeteneği hatırlatıcısı *(P12, P30)* | Müzayede *(Auctionator)* |
| Ekran: Bilgi çubuğu, Tehdit sayacı, Savaş Yazısı, Arayüz *(P12–P19)* | Eğitim listesi |
| Waypoint: TomTom → Blizzard → **CraftBuddy yön oku (Nav Pill)** ve adım adım yol tarifi *(P11, P17)* | Tıklayınca buff atma (secure buton, ADR-010) |
| Tam TR/EN desteği: ilk açılışta dil seçimi, anında dil değişimi, oyun terimleri seçeneği | Diğer diller (mimari hazır: yeni bir `Locales/xxXX.lua` yeterli) |

## Başarı ölçütleri

- Açık bir özellik beklediği anda çalışır (satıcıda tamir, görev vericide kabul, buff düşünce ikon); kapalı bir özellik hiçbir olay dinlemez.
- Oturum boyunca **sıfır** Lua hatası (BugSack temiz).
- İki dilde de hiçbir ekranda çevrilmemiş metin, ham anahtar veya taşan metin yok.
- Popüler addon setleriyle (12 §6) birlikte sıfır Lua hatası ve sıfır taint kaydı.
- Ana pencere açıkken bile FPS etkisi ölçülemez düzeyde (< 0.1 ms/frame ortalama).
- Kullanıcı, CraftBuddy'nin ekran görüntüsüne baktığında "bu Blizzard'ın kendi UI'ı gibi duruyor ama daha şık" der.

## Gelecek modül fikirleri (mimariyi bunlar için hazırla)

Bu fikirler mimarinin esnekliğini test etmek için listelenir. Sıra kullanıcı tarafından belirlenir; her biri önce "başka bir addon bunu zaten iyi yapıyor mu?" sorusundan geçer (ADR-060).

- **Envanter yardımcısı:** tamir maliyeti uyarısı, çanta dolu uyarısı.
- **Seviye asistanı:** yeni seviyede öğrenilecek yetenekler hatırlatıcısı.
