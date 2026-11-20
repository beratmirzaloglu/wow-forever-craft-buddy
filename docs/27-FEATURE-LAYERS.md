# 27 · Modül: Katmanlar (`Modules/Layers`, `Services/Layers`)

> **Kaldırıldı (ADR-092, 2026-11-20, kullanıcı kararı).** Bu doküman geçmiş için duruyor; kod ve veri 1.1.0'da silindi.
>
> **Eski durum:** Yazıldı, oyunda doğrulanmadı (C7-1 … C7-6, bkz. `08-ROADMAP.md`). Karar: ADR-082. Doğrulanacak API'ler: `01-TARGET-CLIENT.md` V145–V150. Oyun içi kontrol: `09-TESTING.md` §0 9z39.

## Amaç

Forever kalabalık bölgeleri kopyalara ("katman") böler. Oyuncu hangi katmanda olduğunu, CraftBuddy kullanan arkadaşlarının ve lonca üyelerinin hangi katmanda olduğunu görsün; bölgesindeki bir arkadaşının katmanına tek tıkla geçsin.

Kenar çubuğunda ayrı öğe: **SOSYAL › Katmanlar** (`layers` glifi). Bütün katman ayarları bu sayfada.

Forever için birçok katman addon'u var (Bulo Layer Forever, Forever Layer Hop, ForeverLayers, LayerSwap). ADR-060'ın istisnası kullanıcı kararıdır (ADR-082). CraftBuddy'nin farkı: sadece arkadaşlar ve lonca, yabancılara davet isteği yok, sohbet spam'i yok.

## Kullanıcı hikayeleri

- **S90.** Hangi katmanda olduğumu göreyim: sayfada ve isteyince bilgi çubuğunda.
- **S91.** Katmanım değişince sohbette haber alayım (varsayılan açık).
- **S92.** Arkadaşlarımın ve loncamın katmanını göreyim: sayfada, oyuncu tooltip'inde ve bilgi çubuğunun tooltip'inde (varsayılan açık).
- **S93.** Minimap butonuna sağ tıklayınca `Katman değiştir ▸` altında bölgemde başka katmanda olan arkadaşlarım `xyz - Katman 3` diye listelensin; benim katmanımdakiler listede olmasın.
- **S94.** Birine tıklayınca o beni davet etsin (grubu yoksa), ben kabul edeyim, katmanım değişince grup kendiliğinden dağılsın.

## Katmanı okumak (`Services/Layers.lua`)

Forever'da katmanı veren bir API yok. Her yaratığın GUID'i bulunduğu bölge kopyasını taşır (V145):

```
Creature-0-<sunucu>-<instance>-<zoneUID>-<npcID>-<spawnUID>
```

- `Layers.Parse(guid)`: sadece `Creature` ve `Vehicle`. Oyuncu, evcil hayvan ve obje okunmaz (evcil hayvan oyuncuyla katman değiştirir). `zoneUID` onluk sayıdır, 0 geçersiz.
- **Kaynaklar:** `UPDATE_MOUSEOVER_UNIT` (`mouseover`), `PLAYER_TARGET_CHANGED` (`target`), `NAME_PLATE_UNIT_ADDED` (`nameplateN`). Katman değiştirme sürerken saniyede bir `Layers:Scan()` hedefi, fareyi, `softinteract`'ı ve bütün isim plakalarını okur.
- **Bölge anahtarı:** `zoneUID` sadece kendi bölgesinde anlamlıdır. Katman `{ map, id }`, `map` oyuncunun bölge haritasıdır (`Compat.GetPlayerZoneMap`: en iyi harita, mağara ve mikro haritalardan bölgeye çıkılır).
- **Gürültü (`Layers.Observe`):** bölgedeki ilk okuma hemen alınır (`first`). Farklı bir id iki **farklı** NPC'de görülmeden katman değişmiş sayılmaz (`Layers.CONFIRM = 2`, `changed`). Sınırda öbür bölgenin NPC'si ya da tek tuhaf NPC katmanı değiştirmez.
- **Bölge değişince** (`ZONE_CHANGED_NEW_AREA`, `PLAYER_ENTERING_WORLD`) katman unutulur (`zone`, bildirim yok). Zindanda okunmaz.
- **Numara:** "Katman 2", id'nin bu oturumda bu bölgede bilinen id'ler (kendi okumalar + arkadaşların bildirdikleri) arasındaki sırasıdır, küçükten büyüğe (`Layers.NumberOf`). Yeni bir id öğrenilince numaralar kayabilir; ham id bilgi çubuğunun tooltip'inde ve `/craftbuddy debug layers`'ta görünür.
- **Sadece biri isterken:** `Acquire(owner)` / `Release(owner)`. Sahibi yoksa olay kaydı yok (ADR-072). Sahipler: Katmanlar modülü, bilgi çubuğunun `layer` öğesi, süren katman değiştirme.
- Mesajlar: `CRAFTBUDDY_LAYER_CHANGED(layer, previous, reason)`, `CRAFTBUDDY_LAYER_PEERS`.

## Paylaşım (`Modules/Layers/Module.lua`)

Addon mesajı, ön ek `CraftBuddyL`, alanlar `|` ile (`Logic.lua`):

| Mesaj | Anlam |
|---|---|
| `S\|1\|<map>\|<id>\|r\|<guid>\|<davet adı>` veya `…\|-\|…` | Benim katmanım (id 0: henüz bilinmiyor). `r`: "seninkini de söyle" |
| `H\|1\|<map>\|<id>\|<guid>\|<davet adı>` | "Beni davet et, senin katmanına geçmek istiyorum" (tek bir arkadaşa) |
| `N\|1\|<sebep>` | "Davet edemiyorum": `off`, `combat`, `instance`, `group`, `layer`, `fail` (oyun adı bulamadı) |

`guid` gönderenin oyuncu GUID'i, `davet adı` oyunun onu davet ettiği ad (`Ad-Realm`, `GetNormalizedRealmName`). 0.2.27'de eklendi. Addon mesajının geldiği ad her zaman davet edilebilir bir ad değil: kullanıcı raporu (2026-11-15) `Cannot find player 'Vanlera Unseen-CAMWOWEU5Realm6PvP'`. Eski istemciler bu alanları göndermez, yenisi onların mesajını yine okur.

Sürüm alanı değişirse eski istemci yeni mesajı yok sayar.

- **Kime:**
  - Lonca kanalı (`GUILD`).
  - Çevrimiçi karakter arkadaşları (`WHISPER`).
  - Bu oyunu oynayan Battle.net arkadaşları (`BNSendGameData`, aynı `WOW_PROJECT_ID`).
  - Ayarla lonca ve arkadaşlar ayrı ayrı kapatılır.
- **Ne zaman:**
  - Açılıştan 5 sn sonra herkese "merhaba" (`r` bayraklı).
  - Katman değişince 2 sn sonra bir güncelleme, ama sadece lonca kanalına ve CraftBuddy kullandığı görülen arkadaşlara.
  - Her 10 dakikada bir tazeleme. Arkadaş bilgisi 25 dakika yenilenmezse silinir (`Layers.PEER_TTL`).
  - `r` alan herkes 0–3 sn bekleyip kendi durumunu fısıltıyla gönderir; böylece bütün lonca aynı anda cevap vermez.
- **Hız:** gönderimler tek kuyrukta. 8 mesajlık bir patlama, sonra saniyede bir (`Logic.Spend`, istemcinin önek başına sınırı).
- **Kimden dinlenir:**
  - `GUILD` kanalı → lonca.
  - Fısıltı → arkadaş listesinde (`C_FriendList.GetFriendInfo`) ya da lonca listesinde (`GetGuildRosterInfo`, dakikada bir tazelenir) olan biri.
  - Battle.net verisi → Battle.net arkadaşı.
  - Başka kimse dinlenmez (`Logic.Allowed`). Kendi mesajın yok sayılır.

## Görünen yerler

- **Sayfa** (`Page.lua`):
  - KATMANIN kartı: bulunduğun katman (`Katman 2 · Durotar`), katman değişince haber ver, bilgi çubuğuna bağlantı.
  - "Arkadaşlar ve loncayla paylaş" özellik kartı: Lonca, Arkadaşlar, Tooltip'lerinde göster ve arkadaş listesi. Listede her satır ad, `bölge · Katman n` ve sağda `Geç` düğmesi (aynı bölgede, başka katman) ya da `Senin katmanın` / `Başka bölgede`.
  - "Katman değiştir" özellik kartı: nasıl çalıştığı ve `Katmanımı isteyen arkadaşlarımı davet et`.
- **Tooltip:** oyuncu tooltip'ine `CraftBuddy · Katman 3 · Durotar` ya da `… · senin katmanın`. Kanca `TooltipDataProcessor` (Unit), özellik ilk açıldığında bir kez kurulur, kapalıyken ilk satırda döner.
- **Bilgi çubuğu:** `layer` öğesi (varsayılan kapalı; Öğeler listesinden açılır). Değer `Katman 2`. Tooltip'te bölge, ham id, görülen katman sayısı ve arkadaşların listesi. Tıklayınca Katmanlar sayfası.
- **Bildirim:** `Katmanın değişti: Katman 1 > Katman 2 (Durotar)`. Bölge değişimi sayılmaz.

## Katman değiştirme

**Hızlı menü** (`QuickMenu:AddEntry`, yeni): `Katman değiştir (Katman 1) ▸`. Alt menüde `Layers:Hosts()` listelenir: aynı bölgede, bilinen ve senden farklı katmandaki arkadaşlar, `xyz - Katman 3`. Kimse yoksa sönük `Bu bölgede başka katmanda arkadaş yok`. Senin katmanındaki arkadaşlar da sönük, tıklanamaz satır olarak altta: `xyz - Katman 1 (senin katmanın)` (kullanıcı isteği 2026-11-15; arkadaşın bilgisinin geldiği de böylece görülür). Katmanın henüz bilinmiyorsa `bir NPC'nin üzerine gel`.

**İsteyen taraf:**

1. `Logic.CannotAsk` kontrol eder: süren istek, savaş, zindan, grupta olmak, bilinmeyen katman, başka bölge, aynı katman. Engel varsa sohbete sebebi yazar.
2. Arkadaşa `H` gönderir ve 30 sn davet bekler (`PARTY_INVITE_REQUEST`). Sadece o arkadaşın daveti otomatik kabul edilir (`AcceptGroup` + `PARTY_INVITE` / `PARTY_INVITE_XREALM` penceresini kapat). Başka davetler oyuncunundur; sohbete davetin kimden geldiği yazılır (`{from} davet gönderdi, {name} değil`). Bu arada oyuncu gruba girerse (`GROUP_ROSTER_UPDATE`, daveti kendisi kabul etti) değişiklik 3. adımdan sürer; "davet göndermedi" yazılmaz (0.2.31).
3. Gruba girince 90 sn boyunca saniyede bir çevre okunur. Arkadaşın katmanı (`map` ve `id`) görülünce `C_PartyInfo.LeaveParty()` çağrılır; iki kişilik grup bununla dağılır. Sohbete `Artık Katman 3 katmanındasın` yazılır.
4. 90 sn içinde yeni katman görülmezse grupta kalınır, sohbete yazılır. Gruptan ayrılmak oyuncunundur: katman değişmişken ayrılmanın geri gönderip göndermediği V148'de doğrulanacak.

**Ev sahibi** (`Logic.HostAnswer`, `hop.host`, varsayılan açık):

- Fısıltıyla gelen `H` için davet atılır (`C_PartyInfo.InviteUnit`), ancak şu koşullarda: ayar açık, savaşta değil, zindanda değil, grupta değil ve istenen katmanda.
- Davet adı sırası (`Logic.InviteNames`): arkadaşın gönderdiği davet adı, mesajın geldiği ad, sonra onun kısaltmaları (`Vanlera Unseen-Realm` > `Vanlera-Realm` > `Vanlera Unseen` > `Vanlera`). Oyun 2 sn içinde "Cannot find player '<ad>'" derse (`CHAT_MSG_SYSTEM`, `ERR_BAD_PLAYER_NAME_S`) sıradaki denenir. Hiçbiri olmazsa arkadaşa `N|fail` gider, iki tarafa da sohbet satırı yazılır.
- İsteyen taraf daveti GUID ile tanır (`PARTY_INVITE_REQUEST` 7. argümanı, `Logic.Matches`). GUID tutmazsa ad yine denenir: 7. argüman Forever'da doğrulanmadı (V91) ve 0.2.27'de sadece GUID'e bakmak arkadaşın kendi davetini kabul ettirmedi (kullanıcı raporu 2026-11-16: oyun kabul penceresi açtı, sonra "davet göndermedi"). Adın ilk kelimesi sadece iki taraftan birinde GUID yoksa yeter.
- Fısıltının geldiği kişi arkadaş listesinde ya da lonca listesinde bulunmazsa (başka realm, liste henüz yüklenmedi) ama daha önce lonca kanalından ya da arkadaş fısıltısından duyulmuşsa, isteği yine cevaplanır (0.2.31). Oyuncu tooltip'i de arkadaşı önce GUID ile bulur.
- Aksi halde `N|sebep` gönderilir.
- Lonca kanalından gelen `H` yok sayılır.

## Ayarlar (`CraftBuddyDB.modules.Layers`)

```lua
share = { enabled = true, guild = true, friends = true },
tooltip = { enabled = true },
notify = { enabled = true },
hop = { enabled = true, host = true },
```

- Hepsi varsayılan açık (kullanıcı isteği 2026-11-15, ADR-082).
- `share` kapalıyken tooltip ve katman değiştirme de çalışmaz.
- Hepsi kapalıyken ve bilgi çubuğunda `layer` öğesi yokken hiçbir olay, mesaj öneki, ticker ya da kanca yok.
- Güvenli modda hepsi durur.
- Özellik kaydı (Ayarlar → Özellikler, Genel bakış): `layers.share`, `layers.notify`, `layers.hop`.

## Uyumluluk (12)

- Başka katman addon'larına dokunulmaz, mesajları okunmaz. Aynı anda çalışabilirler.
- Kolaylıklar'daki "grup davetlerini kabul et" de açıksa aynı davet iki kez kabul edilmeye çalışılır; zararsız.
- Blizzard'ın arkadaş listesi ve lonca penceresi değiştirilmez: liste CraftBuddy'nin sayfasında, katman oyuncunun tooltip'inde (`TooltipDataProcessor`).

## Kabul kriterleri

- [ ] Yeni kurulumda sayfa SOSYAL › Katmanlar'da. Bir NPC'nin üzerine gelince `Bulunduğun katman: Katman 1 · <bölge>`.
- [ ] Başka bir katmana geçince (gruba girip) sohbette `Katmanın değişti: …` var; bölge değişince yok.
- [ ] CraftBuddy kullanan iki lonca üyesi birbirinin katmanını sayfada ve oyuncu tooltip'inde görüyor; aynı bölgede farklı katmandaysalar hızlı menüde birbirlerini görüyorlar, aynı katmandaysalar görmüyorlar.
- [ ] Hızlı menüden arkadaşa tıklayınca davet geliyor, kendiliğinden kabul ediliyor, katman değişince grup dağılıyor. İki tarafta da sohbet satırları doğru.
- [ ] Arkadaş grupta ya da savaştaysa istek sebebini söyleyerek reddediliyor.
- [ ] Bütün anahtarlar kapalıyken `/craftbuddy debug layers` okumanın kapalı olduğunu söylüyor, tooltip satırı yok, hızlı menüde öğe yok.
- [ ] Bilgi çubuğunda Katman öğesi açılınca değer ve tooltip doğru, tıklayınca sayfa açılıyor.
- [ ] Tüm metinler TR/EN, dil değişimi reload'suz.
- [ ] `tests/layers_spec.lua` yeşil.
