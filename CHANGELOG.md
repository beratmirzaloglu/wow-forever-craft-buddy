# CraftBuddy

## 1.3.3-alpha.3

- **Only bandages, on First Aid.** First Aid also makes potions and antidotes, so the cheapest way could leave the
  bandages (Anti-Venom from 80 to 130). A switch, **Only bandages**, keeps the guide to bandages: on the profession's
  Path beside the mode, and in the panel beside the profession window, both on one setting. The steps, the list, the
  shopping list and Today follow it. Off by default.
- **Forever Leveling BiS as an upgrade source.** Besides Pawn, ForeverGear and OneForAll, CraftBuddy now reads
  Forever Leveling BiS through its public API: the guide's Upgrades, the Upgrades tab, Missing recipes, the Disenchant
  list and the quest reward glow can follow its word. An upgrade is what gets its green arrow (its main spec's gain
  of at least its upgrade threshold), gear for a later level included, and the percentage is the gain against the
  score of everything you wear, so the biggest upgrade is the one it scores highest. Pick it under **Upgrades from**;
  on Automatic it comes after ForeverGear and Pawn. Switch it off in Settings → Compatibility.
- **The route beside the profession window no longer counts a recipe you do not know.** Some recipes share their
  name with another version in the game's data (Guardian Pants, Golden Scale, Turtle Scale, Big Voodoo …). Knowing
  one made the route take the other as known too: at Leatherworking 176 it said "Guardian Pants 176–185" in orange,
  while yours is gray there and gives no points. It now goes by the recipe the window lists.
- **The Path's cost, cap by cap.** On a profession's Path, the line over the steps now has a line per rank cap, each
  from your skill now: what the way takes to 150, to 225 and to 300 (or to where it stops).

**Türkçe**

- **İlk Yardım'da sadece bandajlar.** İlk Yardım iksir ve panzehir de yapıyor, bu yüzden en ucuz yol bandajdan
  çıkabiliyordu (80'den 130'a Anti-Venom). **Sadece bandajlar** anahtarı rehberi bandajda tutuyor: mesleğin Yol
  sayfasında modun yanında ve meslek penceresinin yanındaki panelde, ikisi tek ayar. Adımlar, liste, alışveriş listesi
  ve Bugün buna uyuyor. Varsayılan kapalı.
- **Yükseltme kaynağı olarak Forever Leveling BiS.** Pawn, ForeverGear ve OneForAll'ın yanında CraftBuddy artık
  Forever Leveling BiS'i de herkese açık API'siyle okuyor: rehberin Yükseltmeleri, Yükseltmeler sekmesi, Eksik
  tarifler, Disenchant listesi ve görev ödülü parlaması onun sözüne uyabilir. Yükseltme, onun yeşil ok koyduğu eşya
  (ana uzmanlığa kazancı yükseltme eşiğine ulaşan), ileride giyilecek ekipman da dahil; yüzde, kazancın giydiğin her
  şeyin puanına oranı, yani en büyük yükseltme onun en yüksek puan verdiği. **Yükseltmelerin kaynağı**'ndan seç;
  Otomatik'te ForeverGear ve Pawn'dan sonra gelir. Ayarlar → Uyumluluk'tan kapatılabilir.
- **Meslek penceresinin yanındaki yol bilmediğin tarifi saymıyor.** Oyunun verisinde bazı tarifler başka bir
  sürümle aynı adı taşıyor (Guardian Pants, Golden Scale, Turtle Scale, Big Voodoo …). Birini bilmek, yolun ötekini de
  bilinen saymasına yol açıyordu: Deri İşçiliği 176'da "Guardian Pants 176–185" turuncu görünüyordu, oysa seninki
  orada gri ve puan vermiyor. Artık pencerenin listelediği tarife bakılıyor.
- **Yol'un maliyeti, sınır sınır.** Bir mesleğin Yol sayfasında adımların üstündeki satır artık her rütbe sınırı için
  bir satır, hepsi bulunduğun beceriden: 150'ye, 225'e ve 300'e kadar (ya da yolun durduğu yere kadar) ne tuttuğu.

## 1.3.2

- **The queue's list in Auctionator.** With Auctionator installed, what the queue still needs from the auction house
  is a shopping list there by itself: "CraftBuddy · Leatherworking queue" (one per profession). It changes as the
  queue does, is written again when the auction house opens, and goes when the queue is empty. **Send to Auctionator**
  on the List tab now makes a list of its own, with the time in its name, so the queue's list stays too. Switch it off
  with **Queue list in Auctionator** on the skill-up guide's card.
- **OneForAll as an upgrade source.** Besides Pawn and ForeverGear, CraftBuddy now reads OneForAll's Gear Value: the
  guide's Upgrades, the Upgrades tab, Missing recipes, the Disenchant list and the quest reward glow can follow
  OneForAll's word, with its upgrade percentage. Pick it under **Upgrades from**; on Automatic it comes after
  ForeverGear and Pawn. Switch it off in Settings → Compatibility.
- **Upgrades tab.** Blacksmithing, Leatherworking, Tailoring and Engineering have an **Upgrades** tab beside Profit in
  CraftBuddy's window: what the profession makes (known recipes, and what a trainer teaches you now) that Pawn or
  ForeverGear calls an upgrade for you, the biggest first, with the same level switch and Pawn scale as the guide
  panel. The profession window need not be open. Click a known recipe to queue one.
- **"Make 6" queues with a click.** On the List tab, a reagent you make yourself for less now goes into the queue,
  at the top, when you click its row. **Queue what you make yourself** still queues all of them.
- **Quiet Enchant presses.** Each press of the Enchant button went "tak tak tak": the profession window's Create button
  and the "replace the enchant?" question coming and going. The game's sound effects now hush for a moment while the
  button presses, and come back right after. **Quiet presses** on the Enchanting page's Settings turns it off.
- **Fixed: the Enchant hint ran past the panel.** Beside the profession window, the text under Do → Enchant went past
  the panel's bottom and over the disenchant list. The panel now makes room for all of it.
- **Fixed: the queue's Craft button did nothing on Enchanting.** An enchant needs a target, so crafting it straight
  away did nothing while Enchant · E worked. On Enchanting the button now reads **Pick <enchant> ×n** and picks the
  enchant in the profession window; then Enchant · E puts it on the item in the target slot, and each press counts the
  queue down. The same goes for the Queue tab and the guide's step button.

**Türkçe**

- **Auctionator'da kuyruk listesi.** Auctionator kuruluysa kuyruğun müzayededen hâlâ alınacakları orada kendiliğinden
  bir alışveriş listesi olur: "CraftBuddy · Leatherworking kuyruğu" (her meslek için bir tane). Kuyrukla birlikte
  değişir, müzayede açılınca yeniden yazılır, kuyruk boşalınca gider. Liste sekmesindeki **Auctionator'a gönder** artık
  adında saat olan kendi listesini yapar; kuyruk listesi de yerinde kalır. Beceri rehberi kartındaki
  **Auctionator'da kuyruk listesi** ile kapatılabilir.
- **Yükseltme kaynağı olarak OneForAll.** Pawn ve ForeverGear'ın yanında CraftBuddy artık OneForAll'ın Gear Value'sunu
  da okuyor: rehberin Yükseltmeleri, Yükseltmeler sekmesi, Eksik tarifler, Disenchant listesi ve görev ödülü parlaması
  OneForAll'ın sözüne, yükseltme yüzdesiyle uyabilir. **Yükseltmelerin kaynağı**'ndan seç; Otomatik'te ForeverGear ve
  Pawn'dan sonra gelir. Ayarlar → Uyumluluk'tan kapatılabilir.
- **Yükseltmeler sekmesi.** Blacksmithing, Leatherworking, Tailoring ve Engineering'de CraftBuddy penceresinde Kâr'ın
  yanında **Yükseltmeler** sekmesi var: mesleğin yaptıklarından (bildiğin tarifler ve eğitmenin şu an öğretebilecekleri)
  Pawn'ın ya da ForeverGear'ın senin için yükseltme saydıkları, en büyüğü önce; rehber panelindeki seviye anahtarı ve
  Pawn ölçeğiyle. Meslek penceresinin açık olması gerekmez. Bildiğin bir tarife tıkla, kuyruğa bir tane eklensin.
- **"6 yap" tıkla kuyruğa.** Liste sekmesinde kendin daha ucuza yaptığın bir malzemenin satırına tıklayınca artık
  kuyruğa, en başa ekleniyor. **Kendin yapacaklarını kuyruğa ekle** yine hepsini ekler.
- **Sessiz Enchant basışı.** Enchant düğmesine her basış "tak tak tak" diyordu: meslek penceresinin Create düğmesi ve
  "eskisinin yerine geçsin mi?" sorusunun açılıp kapanması. Düğme basarken oyunun efekt sesleri bir anlığına kısılıyor,
  hemen ardından geri geliyor. Enchanting sayfasının Ayarlar'ındaki **Sessiz basış** kapatır.
- **Düzeltme: Enchant açıklaması panelden taşıyordu.** Meslek penceresinin yanındaki panelde Yap → Enchant altındaki
  yazı panelin altından taşıp disenchant listesinin üstüne biniyordu. Panel artık yazının tamamına yer açıyor.
- **Düzeltme: Enchanting'de kuyruğun Yap düğmesi bir şey yapmıyordu.** Enchant bir hedef ister; doğrudan yapmaya
  çalışmak hiçbir şey yapmıyordu, Enchant · E ise çalışıyordu. Enchanting'de düğme artık **Seç: <enchant> ×n** diyor
  ve enchant'ı meslek penceresinde seçiyor; sonra Enchant · E onu hedef yuvasındaki eşyaya basıyor ve her basış
  kuyruğu bir azaltıyor. Kuyruk sekmesindeki ve rehber adımındaki düğme de aynı.

## 1.3.1

- **The Fly button sits on the flight map.** When the map shows no pin for the route's next flight, the small
  "Flight: … [Fly]" card now sits at the flight map's bottom right (the game's map or another addon's, like OpenMap)
  instead of the top of the screen, where it covered the route's pill and card.
- **The lure reminder makes a sound.** Casting without a lure now plays a small sound with the note, like the lure
  running out already did. **Play a sound** on the Lure reminder card turns both sounds off.
- **Glows moved to QoL.** The Glows card (quest objects, ore veins, herbs, chests) is now under QoL → When looting,
  not in the Mining and Herbalism settings. Your settings and gather key come along.
- **Upgrade percentages after learning plate.** Learning a new armor or weapon skill (Plate Mail at 40, for
  example) now updates the upgrade percentages on Missing recipes and the guide's Upgrades tab at once, without a
  /reload.
- **More quest objects glow.** A quest object whose name is not in your quest log, like soil you dig for something
  else, did not glow. Now CraftBuddy remembers it once you have looted or used one, and every other one of its kind
  glows while the quest still needs it. Where the game's own tooltip of the object names the quest, it glows at once.
- **Specializations in the guide.** Armorsmith and Weaponsmith (Blacksmithing 200), the master smiths (250),
  Gnomish and Goblin Engineering (200) and Dragonscale, Elemental and Tribal Leatherworking (225) open with a quest.
  When your skill gets there, the guide shows a step that names each choice's quest and who gives it, with a button
  for each that points the arrow there. Today shows the same step, and Missing recipes lists each choice. Once you
  have taken one, the step goes away.
- **Alt + click disenchant is on the Enchanting page.** Its switch moved from Settings → Features to the Enchanting
  page's Settings. The search still finds it.
- **Make it yourself.** The Queue and Shopping lists no longer ask you to buy a reagent your own recipe makes for
  less, like Bolts of Linen Cloth from Linen Cloth. They say "make 93 yourself" with what it saves and list the cloth
  instead. On the Queue tab, **Queue what you make yourself** puts those crafts at the top. The guide's costs count
  the cheaper way too.
- **Send to Auctionator sends only auction items.** Reagents a vendor sells for less, like Coarse Thread, and what
  you make yourself are left out of the shopping list.
- **Fixed: the Disenchant button.** On the Enchanting page's Disenchant tab the button sat under the window: it
  looked dim and a click did nothing. It now stays on top (the Reload now and Enchant buttons too).
- **Kept-out items come back.** Items you right-click out of the Disenchant list are now listed under the rest;
  right-click one to put it back. Hovering an item shows its tooltip, with Pawn's upgrade lines.
- **Disenchant beside the profession window.** With Enchanting open in the game's Professions window, a list on its
  right shows what your bags can disenchant; click an item to disenchant it. Turn it off on the Enchanting page's
  Settings.
- **Fixed: disenchanting from CraftBuddy.** A click on the Disenchant tab's button did not disenchant, and the panel
  beside the profession window did not open (an error the first time). The buttons now cast Disenchant on the item's
  bag slot directly, and the panel opens.
- **Fixed: windows that would not close in combat.** CraftBuddy's click-to-cast buttons were attached to its windows,
  so in combat the skill-up guide could not close and the game said "Interface action failed because of an AddOn".
  The buttons now sit over their place without being attached, and go away while you fight.
- **Click an item to disenchant it.** On the Enchanting page's Disenchant tab a click on an item now disenchants it
  (right-click still keeps it out of the list), and the button at the top no longer looks dim.
- **The disenchant panel sits under the guide.** It opened on top of the skill-up guide the first time; it now moves
  under it as soon as the guide shows.
- **Upgrades are safe from disenchanting.** On the Disenchant tab and panel, an item Pawn (or ForeverGear) calls an
  upgrade shows "upgrade +12%" in green and sits at the bottom; only Shift + click disenchants it, and the
  "Disenchant next" button skips it.
- **Fixed: Alt + click to disenchant in the bags.** The button that appears over the item while Alt is held sat
  under the bag's own buttons; it now sits on top again, right away.
- **Fixed: disenchanting from the Disenchant tab.** The tab's button and its items took no click: CraftBuddy's window
  rises over everything on its layer when clicked, the click-to-cast buttons too. They now sit one layer up (the
  Reload now button in Settings too).
- **Pick Pawn's scale on the guide.** The skill-up guide's Upgrades tab has the same Pawn scale dropdown as Missing
  recipes; both use one setting.
- **Fixed: the way to Dalaran.** Walking from Southshore to Dalaran went first to the Tarren Mill road. It now takes
  the road north from Hillsbrad Fields.

**Türkçe**

- **Uç düğmesi uçuş haritasında.** Harita rotanın sıradaki uçuşunu bir pinle göstermediğinde çıkan küçük
  "Uçuş: … [Uç]" kartı artık ekranın üstünde değil, uçuş haritasının (oyunun ya da OpenMap gibi başka bir addonun
  haritası) sağ alt köşesinde; üstteyken rotanın kapsülü ve kartıyla üst üste biniyordu.
- **Yem hatırlatıcısı ses çıkarıyor.** Yemsiz olta atınca not artık küçük bir sesle geliyor; yemin bitmesi zaten
  böyleydi. Yem hatırlatıcısı kartındaki **Ses çal** ikisinin de sesini kapatır.
- **Işıltılar Kolaylıklar'da.** Işıltılar kartı (görev nesneleri, maden damarları, bitkiler, sandıklar) artık
  Madencilik ve Bitki Toplama ayarlarında değil, Kolaylıklar → Yağmada sekmesinde. Ayarların ve toplama tuşun
  aynen taşındı.
- **Plate öğrenince yükseltme yüzdeleri.** Yeni bir zırh ya da silah becerisi öğrenmek (ör. 40. seviyede Plate Mail)
  Eksik tarifler ve rehberin Yükseltmeler sekmesindeki yükseltme yüzdelerini artık /reload gerekmeden hemen günceller.
- **Daha çok görev nesnesi parlıyor.** Adı görev kaydında geçmeyen görev nesneleri (başka bir şey için kazdığın toprak
  gibi) parlamıyordu. Artık birini yağmaladığında ya da kullandığında CraftBuddy onu hatırlıyor; görev ona ihtiyaç
  duydukça aynı türün geri kalanı parlıyor. Oyunun kendi tooltip'i nesnenin görevini söylüyorsa hemen parlıyor.
- **Rehberde uzmanlıklar.** Zırh ve Silah Demirciliği (Demircilik 200), usta demirciler (250), Gnom ve Goblin
  Mühendisliği (200), Ejderha Pulu, Elemental ve Kabile Deri İşçiliği (225) bir görevle açılır. Becerin oraya
  gelince rehberde bir adım çıkıyor: her seçeneğin görevi ve görevi veren, her biri için oku oraya çeviren bir düğme.
  Bugün sayfası aynı adımı gösteriyor, Eksik tarifler her seçeneği listeliyor. Birini alınca adım kayboluyor.
- **Alt + tık ile disenchant Enchanting sayfasında.** Anahtarı Ayarlar → Özellikler'den Enchanting sayfasının
  Ayarlar'ına taşındı. Arama onu hâlâ buluyor.
- **Kendin yap.** Kuyruk ve Alışveriş listeleri, kendi tarifinin daha ucuza yaptığı bir malzemeyi (Linen Cloth'tan
  Bolt of Linen Cloth gibi) artık satın almanı istemiyor. "93 tanesini kendin yap" diyor, ne kazandıracağını yazıyor ve
  yerine kumaşı listeliyor. Kuyruk sekmesindeki **Kendin yapacaklarını kuyruğa ekle** bunları en üste koyuyor. Rehberin
  maliyetleri de ucuz yolu sayıyor.
- **Auctionator'a sadece müzayede malzemeleri gidiyor.** Satıcının daha ucuza sattığı malzemeler (Coarse Thread gibi)
  ve kendin yapacakların alışveriş listesine girmiyor.
- **Düzeltme: Disenchant düğmesi.** Enchanting sayfasının Disenchant sekmesindeki düğme pencerenin altında kalıyordu:
  soluk görünüyor, tıklayınca bir şey olmuyordu. Artık hep üstte (Şimdi yeniden yükle ve Enchant düğmeleri de).
- **Listeden çıkarılanlar geri geliyor.** Disenchant listesinden sağ tıkla çıkardığın eşyalar artık altta listeleniyor;
  birine sağ tıklayınca geri dönüyor. Eşyanın üstüne gelince tooltip'i Pawn'ın yükseltme satırlarıyla görünüyor.
- **Meslek penceresinin yanında disenchant.** Oyunun Meslekler penceresinde Enchanting açıkken sağında çantandaki
  disenchant edilebilen eşyaların listesi çıkıyor; birine tıklayınca disenchant ediliyor. Enchanting sayfasının
  Ayarlar'ından kapatılabilir.
- **Düzeltme: CraftBuddy'den disenchant.** Disenchant sekmesindeki düğmeye tıklayınca disenchant olmuyordu, meslek
  penceresinin yanındaki panel de açılmıyordu (ilk açılışta hata). Düğmeler artık Disenchant'ı doğrudan eşyanın çanta
  yuvasına atıyor, panel açılıyor.
- **Düzeltme: savaşta kapanmayan pencereler.** CraftBuddy'nin tıkla-kullan düğmeleri pencerelerine iliştirilmişti; savaşta
  beceri rehberi kapanmıyor, oyun "Interface action failed because of an AddOn" diyordu. Düğmeler artık iliştirilmeden
  yerlerinin üstünde duruyor ve savaşta kalkıyor.
- **Eşyaya tıkla, disenchant edilsin.** Enchanting sayfasının Disenchant sekmesinde bir eşyaya tıklayınca artık
  disenchant ediliyor (sağ tık yine listeden çıkarır); üstteki düğme de artık soluk görünmüyor.
- **Disenchant paneli rehberin altında.** İlk açılışta beceri rehberinin üstüne açılıyordu; artık rehber görünür
  görünmez onun altına geçiyor.
- **Yükseltmeler disenchant'tan korunuyor.** Disenchant sekmesinde ve panelde Pawn'ın (ya da ForeverGear'ın) yükseltme
  saydığı eşyanın yanında yeşil "yükseltme +%12" yazıyor ve listenin sonunda duruyor; sadece Shift + tık disenchant
  ediyor, "sıradakini disenchant et" düğmesi onu atlıyor.
- **Düzeltme: çantada Alt + tık ile disenchant.** Alt basılıyken eşyanın üstüne gelen düğme çantanın kendi
  düğmelerinin altında kalıyordu; artık yine en üstte ve hemen yerinde.
- **Düzeltme: Disenchant sekmesinden disenchant.** Sekmenin düğmesi ve eşyaları tık almıyordu: CraftBuddy penceresi
  tıklanınca kendi katmanındaki her şeyin, tıkla-kullan düğmelerinin de üstüne çıkıyordu. Düğmeler artık bir üst
  katmanda (Ayarlar'daki Şimdi yeniden yükle düğmesi de).
- **Rehberde Pawn ölçeği.** Beceri rehberinin Yükseltmeler sekmesinde Eksik tarifler'deki Pawn ölçeği seçicisi var;
  ikisi aynı ayarı kullanıyor.
- **Düzeltme: Dalaran yolu.** Southshore'dan Dalaran'a yürüme önce Tarren Mill yoluna götürüyordu. Artık Hillsbrad
  Fields'tan kuzeye çıkan yolu kullanıyor.

## 1.3.0

A simpler CraftBuddy: the same few tabs on every page, settings out of the way, and a first page that says what to do.

- **Today.** Each session the window first opens on a new home page: one step for each of your professions (make this
  recipe, fish there, gather in that zone, learn the next rank) with one button that does it or takes you there.
  Below it: what waits in your craft list, your last session and three shortcuts worth knowing. No profession yet? It
  tells you how to get one. Later opens in the session go back to the page you left.
- **The same tabs on every profession.** Crafting: **Path** (the steps to 300 and the recipes to learn) · **List**
  (your queue and everything to buy) · **Profit**. Fishing: **Path** · **Fish** · **Sessions**, down from eight tabs.
  Gathering: **Path** · **Sessions**. When a tab holds more than one view, a small switch on top picks it.
- **⚙ Settings at the end of the tab row.** Each profession's settings (one-key fishing, the sound enhancer, glows,
  the profession window panel …) moved out of the tabs into a panel the **⚙ Settings** button opens.
- **Fishing opens on what to do now:** the nearest water where no fish gets away, a Directions button, and what that
  fish cooks into.
- **Welcome, step 3:** after the language and the look, the welcome window lists what CraftBuddy will do for you, each
  with its switch. It asks nothing; it shows what is on.
- **Quick menu:** your next step sits right under Open CraftBuddy.
- **QoL tabs named by when they work:** At vendors · When looting · In quests · When asked · On screen · General.
- **Settings in three tabs:** General (with Profiles) · Features · Advanced.
- **CraftBuddy says it is CraftBuddy:** the info bar's and the session window's tooltips name it.
- **Fixed:** in the Classic look with English chosen, the welcome window's Turkish lines showed boxes (the game's font
  cannot draw ğ ş İ).

**Türkçe**

Daha sade bir CraftBuddy: her sayfada aynı birkaç sekme, ayarlar yolun dışında ve ne yapacağını söyleyen bir ilk sayfa.

- **Bugün.** Pencere her oturumda önce yeni bir ana sayfayla açılıyor: her mesleğin için tek adım (şu tarifi yap,
  şurada balık tut, şu bölgede topla, sıradaki rütbeyi öğren) ve onu yapan ya da seni oraya götüren tek bir düğme.
  Altında: listende bekleyen, son oturumun ve bilmen gereken üç kısayol. Henüz mesleğin yoksa nasıl alacağını söylüyor.
  Oturumdaki sonraki açılışlar bıraktığın sayfaya döner.
- **Her meslekte aynı sekmeler.** Üretim: **Yol** (300'e kadar adımlar ve öğrenilecek tarifler) · **Liste** (kuyruğun ve
  alınacak her şey) · **Kâr**. Balıkçılık: **Yol** · **Balıklar** · **Oturumlar**; sekiz sekmeden üçe. Toplama: **Yol** ·
  **Oturumlar**. Bir sekmede birden fazla görünüm varsa üstteki küçük seçici onu açıyor.
- **⚙ Ayarlar sekme satırının sonunda.** Her mesleğin ayarları (tek tuşla balık, ses güçlendirici, ışıltılar, meslek
  penceresi paneli …) sekmelerden çıkıp **⚙ Ayarlar** düğmesinin açtığı bir panele taşındı.
- **Balıkçılık şimdi ne yapacağınla açılıyor:** hiç balığın kaçmadığı en yakın su, Yol tarifi düğmesi ve o balığın
  Aşçılıkta ne olacağı.
- **Karşılama, 3. adım:** dil ve görünümden sonra karşılama penceresi CraftBuddy'nin senin için ne yapacağını, her birinin
  anahtarıyla listeliyor. Bir şey sormuyor; açık olanı gösteriyor.
- **Hızlı menü:** sıradaki adımın "CraftBuddy'yi aç"ın hemen altında.
- **Kolaylıklar sekmeleri ne zaman çalıştıklarına göre:** Satıcıda · Yağmada · Görevde · Biri isteyince · Ekranda · Genel.
- **Ayarlar üç sekmede:** Genel (Profiller dahil) · Özellikler · Gelişmiş.
- **CraftBuddy kendini tanıtıyor:** bilgi çubuğunun ve oturum penceresinin tooltip'i onun adını söylüyor.
- **Düzeltme:** Klasik görünümde İngilizce seçiliyken karşılama penceresinin Türkçe satırları kutu gösteriyordu (oyunun
  fontu ğ ş İ çizemiyor).

## 1.2.2

- **Skinning key.** Pick a key on the Skinnable corpses card: while a corpse you can skin is in front, it skins it,
  no aiming, no clicking. Not on a grey corpse; the rest of the time the key does what you bound to it. It can be the
  same key as the gather key.
- **Skinnable corpses: just the hide.** The game's own hide sits over the corpse, a little bigger: grey from afar, as
  the game shows it, coloured and glowing once you are close enough to skin it. With Blizzard's nameplates the
  corpse's nameplate (name, empty health bar, level) is hidden. With Platynator its own hide stays and CraftBuddy only
  adds the glow behind it; Platynator's nameplate is its own (on a corpse still targeted it shows in full).
- **Brighter once in reach.** An ore vein or herb your skill allows glows small, dim and still from afar, and grows,
  breathes and shines with a second halo once you are close enough to gather it: you can tell when a click works.
- **Fixed:** the game's pick showed over a glowing ore from afar (with Blizzard's nameplates and with Platynator).
- **Pawn's upgrades.** Missing recipes and the guide's Upgrades show Pawn's percentages (they showed only with
  ForeverGear); pick the Pawn scale they follow above the list. The best quest reward glows by Pawn too. Before,
  CraftBuddy waited for a Pawn flag other addons cannot see, and the guide stayed on "Checking the items…".
- **Fixed: profiles.** Choosing, copying or resetting a profile (and Reset in Settings) changed the settings but the
  game blocked the reload ("Interface action failed because of an AddOn"). Now a **Reload now** button shows on the
  Profiles card; or type /reload.
- **Another addon's warning only when it does the same.** Leatrix Plus warns only with its own repair, junk, loot,
  resurrection or quest option on; Questie's own quest automation is recognised too.
- **QoL in tabs.** Vendor & loot · Quests · Social · Interface: one tab of cards at a time instead of one long
  list, General under each. The search still goes straight to a setting.
- **Auto-accept and auto turn in quests** are back in QoL (Quests tab), both off until you switch them on. Hold
  Shift to do it yourself; with a choice of rewards you pick (the best one glows).
- **Routes fly from a flight master you do not know yet** when that is faster (walk there, learn it, fly). No more
  detours just to learn flight paths: from Nighthaven a ~10 minute flight had become a 39 minute route.

**Türkçe**

- **Deri yüzme tuşu.** Deri yüzülebilir cesetler kartından bir tuş seç: önünde derisini yüzebileceğin bir ceset varken
  o tuş derisini yüzer, nişan almadan, tıklamadan. Gri cesette değil; geri kalan zamanda tuş ona atadığın şeyi yapar.
  Toplama tuşuyla aynı tuş olabilir.
- **Deri yüzülebilir cesetler: sadece post.** Cesedin üstünde oyunun kendi postu, biraz daha büyük: uzaktan oyunun
  gösterdiği gibi gri, yüzebileceğin mesafeye girince renkli ve parlıyor. Blizzard nameplate'lerinde cesedin
  nameplate'i (ad, boş can çubuğu, seviye) gizleniyor. Platynator'da onun kendi postu kalıyor, CraftBuddy sadece
  arkasına ışık koyuyor; Platynator'ın nameplate'i onun (hâlâ hedefteki cesette tam görünür).
- **Erişince daha parlak.** Becerinin yettiği maden ya da bitki uzaktan küçük, soluk ve hareketsiz parlıyor;
  toplayabileceğin mesafeye girince büyüyor, nefes alıyor ve ikinci bir haleyle parlıyor: tıklayınca toplanacağını
  anlayabiliyorsun.
- **Düzeltme:** parlayan madenin üstünde uzaktan kazma çıkıyordu (Blizzard nameplate'lerinde de Platynator'da da).
- **Pawn yükseltmeleri.** Eksik tarifler ve rehberin Yükseltmeler sekmesi Pawn'ın yüzdelerini gösteriyor (sadece
  ForeverGear ile çıkıyordu); listenin üstünden hangi Pawn ölçeğine göre olacağını seç. En iyi görev ödülü de Pawn'a
  göre parlıyor. Önceden CraftBuddy, Pawn'ın başka addonların göremediği bir işaretini bekliyordu ve rehber
  "Eşyalara bakılıyor…" yazısında kalıyordu.
- **Düzeltme: profiller.** Profil seçmek, kopyalamak ya da sıfırlamak (ve Ayarlar'daki Sıfırla) ayarları değiştiriyor
  ama oyun yeniden yüklemeyi engelliyordu ("Interface action failed because of an AddOn"). Artık Profiller kartında
  **Şimdi yeniden yükle** düğmesi çıkıyor; ya da /reload yaz.
- **Başka addon uyarısı sadece o da yapıyorsa.** Leatrix Plus ancak kendi tamir, çöp, yağma, diriltme ya da görev
  ayarı açıksa uyarı veriyor; Questie'nin kendi görev otomasyonu da tanınıyor.
- **QoL sekmelerde.** Satıcı ve yağma · Görevler · Sosyal · Arayüz: tek uzun liste yerine bir seferde bir sekmenin
  kartları, Genel her sekmenin altında. Arama yine doğrudan ayara götürüyor.
- **Görevleri otomatik kabul et ve teslim et** QoL'e (Görevler sekmesi) geri geldi; ikisi de sen açana kadar kapalı.
  Kendin yapmak için Shift'i basılı tut; ödül seçimi varsa sen seçersin (en iyisi parlar).
- **Rotalar bilmediğin bir uçuş ustasından da kalkıyor**, daha hızlıysa (oraya yürü, öğren, uç). Sadece uçuş noktası
  öğrenmek için yoldan sapma yok: Nighthaven'dan ~10 dakikalık uçuş 39 dakikalık bir rota olmuştu.

## 1.2.1

- **Fixed:** the game's pick or cog still showed over a glowing object from afar and went only once you came close.
- **Bright from afar.** An ore vein or herb your skill allows glowed grey and still from afar (as if your skill were
  too low) and bright only once close. It is bright from afar now; grey only when your skill is really too low.
- **Fixed: Request Stop.** With the main action bar hidden or shown on hover, the taxi's Request Stop button hid with
  it and could not be clicked. It now shows and clicks whenever the game shows it.

**Türkçe**

- **Düzeltme:** parlayan bir nesnenin üstünde oyunun kazması ya da çarkı uzaktan hâlâ görünüyor, ancak yaklaşınca
  gidiyordu.
- **Uzaktan da parlak.** Becerinin yettiği bir maden ya da bitki uzaktan gri ve hareketsiz (becerin yetmiyormuş gibi),
  ancak yaklaşınca parlak görünüyordu. Artık uzaktan da parlak; sadece becerin gerçekten yetmiyorsa gri.
- **Düzeltme: Request Stop.** Ana eylem çubuğu gizli ya da fare üstünde gösterilirken uçuştaki Request Stop düğmesi
  de onunla gizleniyor ve tıklanmıyordu. Artık oyun gösterdiği anda görünüyor ve tıklanıyor.

## 1.2.0

- **Reorder the queue.** In a profession's Queue tab, drag a craft to another place: a thin line shows where it
  lands, and the list scrolls when you hold it at the top or bottom. The top one is crafted first ("Craft next").
- **Change a queued count.** Every queue row has a box with its count: type a number and press Enter (ESC brings
  the old one back). A click on the row no longer removes it; the ✕ button does.
- **Why 44 became 7.** The profession window's count box stops at what your bags can make now, so "Add to queue"
  queued that many. Type a bigger count in the Queue tab; the button's tooltip says so.
- **Craft from the guide.** The step you are on has "Craft n", and so do the next steps' rows for recipes you know.
  It waits for that profession's window to be open. While it crafts, the button (and the Queue tab's) turns into
  **Stop**: the cast going on finishes, the rest are not started. "Show in the trade window" is gone from the card.
- **Tooltips.** Hovering a recipe on the guide's card or rows, or a row in Queue, Shopping and Profit, shows its name
  and reagents with the game's item tooltip under it.

- **Trainers that really teach a recipe.** The guide and Missing recipes showed a trainer recipe at every trainer of
  the profession: Barbecued Buzzard Wing sent Alliance cooks to Stephen Ryback, who does not teach it (only Slagg in
  Hammerfall does). Now a recipe shows only at the trainers who teach it, and one only the other faction's trainers
  teach is not planned as a trainer recipe for you.

- **A counter beside "Add to queue".** In the profession window, ◀ n ▶ beside the button: type a number or use the
  arrows (Shift: ten at a time). It goes past what your bags can make now, which the window's own box does not.
- **Fishing: Level up reworked.** Points come from catches, not from the water, so every water where no fish gets
  away levels you as fast as any other: the nearest ones now come first (the better fish when they are as near).
  Waters below your skill are no longer listed. Pick a lure (None, +25, +50, +75, +100; the strongest in your bags
  until you pick): more waters lose no fish with it, and those say so. Under the list, about how many catches a
  point takes.
- **Your lure ran out.** With the lure reminder on, a small sound and a note when your lure runs out while you
  fish, with the next lure in your bags.
- **More recipe vendors.** Forever's own vendors now show in Missing recipes (1225 recipe items with a place, up
  from 798), e.g. Recipe: Plain Ol' Paletusk at Martha Wellsworth in Riverglades.
- **Fixed:** Expert Fishing - The Bass and You stayed under Next rank after you read it.

- **Trunks have a value in sessions.** A trunk or crate caught while fishing (Iron Bound Trunk, Heavy Crate, locked
  chests, bloated fish) is worth what it holds on average, e.g. about 16 silver for an Iron Bound Trunk at a vendor.
  Open it and what came out counts instead, at its real price; Forever's own trunks count this way too. A trunk with
  a token price of its own (2 copper) no longer shows that.
- **Glows without the cog.** A glowing ore, herb, chest or quest object shows only the glow with its mark in the
  middle (the ! on a quest object); the game's cog over it is gone.
- **/craftbuddy debug glows** now also shows the game's interact targeting option, combat, and whether the game
  gives CraftBuddy the object in front (to find out why glows do not show).
- **Sounds back at once.** The sound enhancer turns the sounds back as soon as a weapon takes your pole's place,
  without the 20 second wait.

**Türkçe**

- **Kuyruğu sırala.** Bir mesleğin Kuyruk sekmesinde bir satırı sürükleyip başka bir yere bırak: bırakılacağı yer
  ince bir çizgiyle görünür, üst ya da alt kenarda tutunca liste kayar. En üstteki önce yapılır ("Sıradakini yap").
- **Kuyruktaki adedi değiştir.** Her kuyruk satırında adedin yazdığı bir kutu var: bir sayı yaz ve Enter'a bas
  (ESC eskisini geri getirir). Satıra tıklamak artık onu silmiyor; ✕ düğmesi siliyor.
- **44 neden 7 oldu.** Meslek penceresinin adet kutusu, çantandakilerle şu an yapabileceğin sayıda duruyor;
  "Kuyruğa ekle" de o kadarını ekliyordu. Daha büyük bir adedi Kuyruk sekmesinde yaz; düğmenin tooltip'i de bunu
  söylüyor.
- **Rehberden üret.** Bulunduğun adımda "n tane yap" var; bildiğin tariflerin sonraki adım satırlarında da. O
  mesleğin penceresi açıkken çalışır. Üretim sürerken düğme (ve Kuyruk sekmesindeki) **Durdur** olur: süren üretim
  biter, sonrakiler başlamaz. "Meslek penceresinde göster" düğmesi karttan kalktı.
- **Tooltip'ler.** Rehber kartında veya satırlarında bir tarifin, ya da Kuyruk, Alışveriş ve Kâr satırlarının
  üstüne gelince adı ve malzemeleri, altında oyunun eşya tooltip'i görünür.
- **Tarifi gerçekten öğreten eğitmenler.** Rehber ve Eksik tarifler bir eğitmen tarifini mesleğin bütün
  eğitmenlerinde gösteriyordu: Barbecued Buzzard Wing, Alliance aşçılarını onu öğretmeyen Stephen Ryback'e
  gönderiyordu (yalnız Hammerfall'daki Slagg öğretiyor). Artık tarif yalnız onu öğreten eğitmenlerde görünüyor;
  sadece karşı tarafın eğitmenlerinin öğrettiği tarif senin için eğitmen tarifi olarak planlanmıyor.
- **"Kuyruğa ekle"nin yanında sayaç.** Meslek penceresinde düğmenin yanında ◀ n ▶: sayı yaz ya da okları kullan
  (Shift: onar onar). Pencerenin kendi kutusunun aksine, çantandakilerle şu an yapabileceğinden fazlasını da alır.
- **Balıkçılık: Seviye atla yenilendi.** Puan sudan değil yakalamadan gelir; balık kaçmayan her su seni aynı hızla
  kasar: artık en yakınlar önce (aynı yakınlıkta balığı iyi olan). Becerinin altındaki sular listelenmiyor. Bir yem
  seç (Yok, +25, +50, +75, +100; sen seçene kadar çantandaki en güçlüsü): yemle daha çok suda balık kaçmaz, o sular
  bunu söyler. Listenin altında bir puan için yaklaşık kaç yakalama gerektiği.
- **Yemin bitti.** Yem hatırlatıcısı açıkken, balık tutarken yemin biterse küçük bir ses ve bir not; çantandaki
  sıradaki yemle.
- **Daha çok tarif satıcısı.** Forever'ın kendi satıcıları artık Eksik tarifler'de (yeri belli tarif eşyası 798'den
  1225'e), örneğin Riverglades'te Martha Wellsworth'teki Recipe: Plain Ol' Paletusk.
- **Düzeltme:** Expert Fishing - The Bass and You okunduktan sonra da Sonraki rütbe'de kalıyordu.
- **Sandıkların oturumda değeri var.** Balıkla çıkan bir sandık ya da kasa (Iron Bound Trunk, Heavy Crate, kilitli
  sandıklar, şişkin balıklar) içinden ortalama çıkan kadar değerli sayılır; örneğin Iron Bound Trunk satıcıya göre
  yaklaşık 16 silver.
  Açınca içinden çıkanlar gerçek fiyatlarıyla onun yerine sayılır; Forever'ın kendi sandıkları da böyle sayılır.
  Kendi fiyatı sembolik (2 copper) olan sandık artık o değeri göstermiyor.
- **Çarksız ışıltılar.** Parlayan maden, bitki, sandık ya da görev nesnesinde sadece ışık ve ortasındaki işaret
  görünüyor (görev nesnesinde !); üstündeki oyunun çark simgesi gitti.
- **/craftbuddy debug glows** artık oyunun etkileşim hedefleme ayarını, savaşta olup olmadığını ve oyunun
  öndeki nesneyi CraftBuddy'ye verip vermediğini de gösteriyor (ışıltıların neden çıkmadığını bulmak için).
- **Sesler hemen geri döner.** Ses güçlendirici, oltanın yerine silah takınca 20 saniye beklemeden sesleri eski
  hâline getiriyor.

## 1.1.0

- **Profiles.** Settings → Profiles, as in most addons: every character uses a profile, Default unless you choose
  another. Make a new one (for one character's own settings, name it after the character), switch between them, copy
  another profile's settings, reset one or delete one. Choosing, copying and resetting reload the interface. A profile
  holds every setting and window position; the language and your characters' data (professions, prices, nodes, the
  queue) stay the same on every profile.
- **"Separate settings for this character" became a profile.** A character that had it on gets its own profile with
  those settings, nothing lost.
- **Ready from the first install.** A new install starts with the helpers most players want already on: skinnable
  corpses, the tracking reminder, glows, the trade window panel and tooltips, the sound enhancer and lure reminder,
  gathering sessions, auto-repair, junk selling, the best food at vendors, the best quest reward, the info bar, the
  addon buttons group, flight times and more. Social automations, fast loot and the mouse circle stay off. Ore and
  herb glows follow your professions (Mining, Herbalism), and the disenchant value and Alt + click disenchant are on
  only for a character who knows Enchanting. Existing installs keep every setting as it is.
- **A shorter welcome.** The first login asks only for the language and the look, and the Classic look starts
  ticked; the "What do you do?" step is gone.
- **The Info Bar** starts with the clock, FPS, latency, durability, gold, bag space and experience, in that order.
- **Faster best quest reward.** The mark no longer waits 2-3 seconds: rewards that cannot be worn never wait for an
  upgrade answer, and the gold coin shows at once (an upgrade found a moment later takes its place).
- **Layers removed.** The Layers page, its info bar element, layer sharing, the tooltip line and changing layers
  through friends are gone, with their saved data.

**Türkçe**

- **Profiller.** Çoğu addondaki gibi Ayarlar → Profiller: her karakter bir profil kullanır, başkasını seçmedikçe
  Varsayılan. Yeni profil oluştur (sadece bir karaktere özel ayarlar için karakterin adını ver), profiller arasında
  geç, başka bir profilin ayarlarını kopyala, birini sıfırla ya da sil. Seçmek, kopyalamak ve sıfırlamak arayüzü
  yeniden yükler. Profil bütün ayarları ve pencere konumlarını tutar; dil ve karakter verilerin (meslekler, fiyatlar,
  noktalar, kuyruk) her profilde aynıdır.
- **"Bu karakter için ayrı ayarlar" profile dönüştü.** Bunu açmış karakter o ayarlarla kendi profilini alır, hiçbir
  şey kaybolmaz.
- **İlk kurulumdan hazır.** Yeni kurulum, çoğu oyuncunun istediği yardımcılar açık başlıyor: deri yüzülebilir
  cesetler, takip hatırlatıcısı, ışıltılar, meslek penceresi paneli ve tooltip'ler, ses güçlendirici ve yem
  hatırlatıcısı, toplama oturumları, otomatik tamir, çöp satışı, satıcıda en iyi yiyecek, en iyi görev ödülü, bilgi
  çubuğu, addon butonlarını toplama, uçuş süreleri ve dahası. Sosyal otomasyonlar, hızlı yağma ve fare halkası kapalı
  kalıyor. Maden ve bitki ışıltıları mesleklerini izliyor (Mining, Herbalism); disenchant değeri ve Alt + tık
  disenchant sadece Enchanting bilen karakterde açık. Mevcut kurulumların hiçbir ayarı değişmiyor.
- **Daha kısa karşılama.** İlk girişte sadece dil ve görünüm soruluyor, Klasik görünüm işaretli geliyor; "Ne
  yapıyorsun?" adımı kalktı.
- **Bilgi çubuğu** saat, FPS, ping, dayanıklılık, para, çantada boş yer ve tecrübe ile, bu sırayla başlıyor.
- **Daha hızlı en iyi görev ödülü.** İşaret artık 2-3 saniye beklemiyor: giyilemeyen ödüller yükseltme cevabı
  beklemiyor, altın işareti hemen geliyor (bir an sonra bulunan yükseltme yerini alıyor).
- **Katmanlar kaldırıldı.** Katmanlar sayfası, bilgi çubuğu öğesi, katman paylaşımı, tooltip satırı ve arkadaşlar
  üzerinden katman değiştirme, kayıtlı verileriyle birlikte kalktı.

## 1.0.0

- **Fixed: the flight still did not glow on OpenMap Flightmap.** Its pins keep the flight point in another form
  than CraftBuddy looked for; now they are found, the glow follows the map as it redraws, and the Fly card shows
  only while the point is out of the map's view.
- **The route's flight glows on other flight maps too.** With a flight map addon such as OpenMap Flightmap, the
  flight point to fly to did not light up; CraftBuddy now finds it on that addon's map. When no map on the screen
  shows it, a small card at the top of the screen says where to fly, and its Fly button flies there.
- **Fixed: Addon buttons kept a button its addon had hidden.** Hiding an addon's minimap button from that addon's
  own settings now takes it out of the Addon buttons grid at once, without a /reload; showing it again brings it
  back.
- **All action bars.** A new "All action bars" choice on Game bars: "Each on its own" or one mode for all eight.
  While it has a mode, the bars' own rows are locked to it, and on hover they come and go together: point at any
  action bar and all of them show, move between them and they stay, leave them and all go.
- **Fixed for good: the hidden XP bar.** 1.0.0-alpha.3 still left it drawn after /reload. CraftBuddy now also
  catches the end of the game's fade and hides the bar's insides while the fade plays.
- **Fixed: a hidden XP bar showing up now and then.** The game fades the XP and reputation bar in and out with its
  own animation, which CraftBuddy did not see, so a hidden bar came back after a bar change and an on-hover bar
  sometimes appeared or vanished on its own. CraftBuddy now hides what is inside the bar and leaves the game's fade
  alone.
- **Action bars on hover.** Conveniences → Game bars now lists the game's action bars (Action Bar 1 to 8, as Edit
  Mode names them), each with its own mode: shown, on hover, hidden in combat or hidden. On hover a bar appears the
  moment the pointer reaches it; a hidden bar takes no clicks; key bindings work in every mode. A bar the game does
  not have is not listed.
- **CraftBuddy 1.0.0.** The first full version: professions, fishing, guides, the queue, Disenchant, conveniences,
  layers, the info bar and routes are all in place.
- **The Experimental section is gone.** Settings → General → Experimental and its test window (`/craftbuddy lab`)
  were there to try bulk crafting, Disenchant and vendor prices in the game; those now live in the Queue, the
  Disenchant window and the guide, so the test window is no longer needed.

**Türkçe**

- **Düzeltme: OpenMap Flightmap'te uçuş hâlâ parlamıyordu.** Pin'leri uçuş noktasını CraftBuddy'nin aradığından
  farklı bir biçimde tutuyor; artık bulunuyorlar, ışık harita yeniden çizildikçe yerini izliyor, Uç kartı sadece
  nokta haritanın görünümü dışındayken çıkıyor.
- **Rotanın uçuşu başka uçuş haritalarında da parlıyor.** OpenMap Flightmap gibi bir uçuş haritası addonu varken
  uçulacak nokta parlamıyordu; CraftBuddy artık onu o addonun haritasında buluyor. Ekrandaki hiçbir harita
  göstermiyorsa ekranın üstünde küçük bir kart nereye uçacağını söylüyor, Uç düğmesi oraya uçuruyor.
- **Düzeltme: Addon butonları, addonun gizlediği düğmeyi tutuyordu.** Bir addonun minimap düğmesini o addonun
  kendi ayarlarından gizleyince düğme artık /reload beklemeden Addon butonları ızgarasından hemen çıkıyor; tekrar
  gösterince geri geliyor.
- **Bütün eylem çubukları.** Oyun çubukları kartında yeni "Bütün eylem çubukları" seçimi: "Her biri ayrı" ya da
  sekizi için tek mod. Mod seçiliyken çubukların kendi satırları kilitlenir; fare üstünde modunda hepsi birlikte
  gelir gider: herhangi bir eylem çubuğunun üstüne gel, hepsi görünür; aralarında gezin, kalırlar; çık, hepsi gider.
- **Gizli XP çubuğu kesin düzeldi.** 1.0.0-alpha.3'te /reload sonrası yine görünür kalıyordu. CraftBuddy artık
  oyunun fade animasyonunun bitişini de yakalıyor ve animasyon sürerken çubuğun içini gizli tutuyor.
- **Düzeltme: gizli XP çubuğu arada görünüyordu.** Oyun XP ve itibar çubuğunu kendi animasyonuyla açıp kapatıyor;
  CraftBuddy bunu görmüyordu. Gizli çubuk çubuk değişiminden sonra geri geliyor, fare üstünde modundaki çubuk arada
  kendiliğinden görünüp kayboluyordu. CraftBuddy artık çubuğun içini gizliyor, oyunun animasyonuna dokunmuyor.
- **Fare üstünde eylem çubukları.** Kolaylıklar → Oyun çubukları artık oyunun eylem çubuklarını da listeliyor (Eylem
  çubuğu 1–8, Edit Mode'da Action Bar 1–8), her biri kendi moduyla: görünür, fare üstünde, savaşta gizli ya da gizli.
  Fare üstünde modunda çubuk imleç gelir gelmez görünür; gizli çubuk tıklanmaz; kısayol tuşları her modda çalışır.
  Oyunda olmayan çubuk listede yok.
- **CraftBuddy 1.0.0.** İlk tam sürüm: meslekler, balıkçılık, rehberler, kuyruk, Disenchant, kolaylıklar, katmanlar,
  bilgi çubuğu ve yol tarifi yerinde.
- **Deneysel bölüm kalktı.** Ayarlar → Genel → Deneysel ve test penceresi (`/craftbuddy lab`) toplu craft'ı,
  Disenchant'ı ve satıcı fiyatlarını oyunda denemek içindi; bunlar artık Kuyruk'ta, Disenchant penceresinde ve
  rehberde, test penceresine gerek kalmadı.

## 0.2.42

- **Fishing and Cooking together.** A new Fish + Cook tab on the Fishing and the Cooking page levels the two at once:
  a card for each Cooking range says which fish to catch and what to cook from it, with the nearest waters where it
  bites (a button puts the arrow on them) and the Fishing they need. The card you are on also counts the raw and
  cooked fish in your bags, names what else a dish takes (spices, water) and warns about a recipe you do not know yet.
- **A real Camping guide.** The Camping tab on the Cooking page now explains what a camp is and how to set one up,
  step by step; lists the three campfire kits (Cooking 1, 95 and 205; they hold 3, 5 and 10 camp objects, not
  people as it said before); and shows your professions' camp objects, then what other professions can bring, each
  with whether you know it, can make it, or which skill it needs. Pointing at one shows the game's tooltip with its
  buff.
- **How to learn each camp object.** Every row now says how it is learned: the first kit comes with Cooking, each
  profession's first camp object from its trainer, every other one from a blueprint. For a blueprint it names the
  boss that drops it and the dungeon (from QuestieDB's Forever data; eight have no known source yet, and it says
  so); the arrow button takes you to the dungeon's entrance. "Find the blueprint" or "Blueprint in your bags" tells
  you what to do next, and the tooltip adds that blueprints can be traded.
- **Many more recipes know where they come from.** The recipe data now reads Forever's own tables for which item
  teaches a recipe (blueprints, Forever's new recipes) and the skill it asks: recipes with a known source went from
  1241 to 2284 of 2490. Missing recipes shows a place for 798 recipe items instead of 711; the others appear there
  once you see them at a vendor.
- **Upgrade switches only where gear is made.** "Sort by upgrade" and "Hide upgrade %" on the Missing recipes tab,
  and the upgrade percentages, show only for Blacksmithing, Leatherworking, Tailoring and Engineering; Cooking, First
  Aid, Alchemy and Enchanting keep just "Only what I can learn now".

**Türkçe**

- **Balıkçılık ve Aşçılık birlikte.** Balıkçılık ve Aşçılık sayfalarındaki yeni Balık + Aşçılık sekmesi ikisini aynı
  anda kastırıyor: her Aşçılık aralığı için bir kart hangi balığı tutup ne pişireceğini, balığın tutulduğu en yakın
  suları (düğme oku oraya çeviriyor) ve gereken Balıkçılık becerisini söylüyor. Bulunduğun kart çantandaki çiğ ve
  pişmiş balığı sayıyor, yemeğin ayrıca istediğini (baharat, su) yazıyor ve bilmediğin tarif için uyarıyor.
- **Gerçek bir Kamp rehberi.** Aşçılık sayfasındaki Kamp sekmesi artık kampın ne olduğunu ve nasıl kurulduğunu adım
  adım anlatıyor; üç kamp ateşi kitini listeliyor (Aşçılık 1, 95 ve 205; 3, 5 ve 10 kamp eşyası alırlar, eskiden
  yazdığı gibi kişi değil); mesleklerinin kamp eşyalarını, sonra diğer mesleklerin getirebileceklerini gösteriyor;
  her birinde biliyor musun, yapabilir misin, yoksa hangi beceri gerekiyor. Üstüne gelince oyunun tooltip'i buff'ını
  gösteriyor.
- **Her kamp eşyası nasıl öğrenilir.** Her satır artık nasıl öğrenildiğini söylüyor: ilk kit Aşçılıkla gelir, her
  mesleğin ilk kamp eşyası eğitmenden, diğerleri plandan (Blueprint). Plan için onu düşüren bossu ve zindanı yazıyor
  (QuestieDB'nin Forever verisinden; sekizinin kaynağı henüz bilinmiyor, bunu da söylüyor); ok düğmesi zindanın
  girişine götürüyor. "Planı bul" ya da "Plan çantanda" sıradaki adımı söylüyor, tooltip planların takas
  edilebildiğini ekliyor.
- **Çok daha fazla tarif nereden geldiğini biliyor.** Tarif verisi artık hangi eşyanın tarifi öğrettiğini (planlar,
  Forever'ın yeni tarifleri) ve istediği beceriyi Forever'ın kendi tablolarından okuyor: kaynağı bilinen tarif 2490'da
  1241'den 2284'e çıktı. Eksik tarifler 711 yerine 798 tarif eşyası için yer gösteriyor; diğerleri bir satıcıda
  gördüğünde görünüyor.
- **Yükseltme anahtarları sadece zırh ve silah yapan mesleklerde.** Eksik tarifler sekmesindeki "Yükseltmeye göre
  sırala" ve "Yükseltme %'sini gizle" ile yükseltme yüzdeleri sadece Demircilik, Deri İşçiliği, Terzilik ve
  Mühendislikte; Aşçılık, İlk Yardım, Simya ve Büyücülükte sadece "Sadece şimdi öğrenebileceklerim" kalıyor.

## 0.2.41

- **Add to queue in the profession window.** At the bottom left of the recipe details, across from Track Recipe, a
  new button puts the picked recipe into CraftBuddy's queue with the count in the window's count box (at least one);
  clicking again adds more, a right click takes it out. Its tooltip says how many are queued. It comes with the
  skill guide and can be turned off on the guide's card.

**Türkçe**

- **Meslek penceresinde Kuyruğa ekle.** Tarif ayrıntılarının sol altında, Track Recipe'nin karşısında yeni bir düğme
  seçili tarifi penceredeki adet kutusundaki sayıyla (en az bir) CraftBuddy'nin kuyruğuna ekliyor; tekrar tıklayınca
  üstüne ekliyor, sağ tık kuyruktan çıkarıyor. Tooltip'i kuyrukta kaç tane olduğunu söylüyor. Beceri rehberiyle
  geliyor, rehber kartından kapatılabiliyor.

## 0.2.40

- **Biggest upgrade first, with its percentage.** The skill guide's Upgrades tab lists what the profession makes from
  the biggest upgrade to the smallest, by the percentage Pawn or ForeverGear writes on the item's tooltip, and shows
  it beside the cost (green, red for a loss); items without one follow, known recipes first and the cheaper craft
  first as before. The tooltip says it too.
- **What your level cannot wear yet is red.** An upgrade that needs a higher level has a red icon, the way the game
  shows it in your bags, and its tooltip says which level it needs. "Only what my level can wear" under the tabs
  hides those and says how many it hid.

**Türkçe**

- **En büyük yükseltme üstte, yüzdesiyle.** Beceri rehberinin Yükseltmeler sekmesi mesleğin yaptıklarını en büyük
  yükseltmeden en küçüğe diziyor; yüzde, Pawn ya da ForeverGear'ın eşyanın tooltip'ine yazdığı ve fiyatın yanında
  görünüyor (yeşil, kayıpsa kırmızı). Yüzdesi olmayanlar arkadan, eskisi gibi bilinen tarifler önce, ucuz yapım önce.
  Tooltip de yüzdeyi söylüyor.
- **Seviyenin yetmediği kırmızı.** Daha yüksek seviye isteyen yükseltmenin ikonu, oyunun çantada gösterdiği gibi
  kırmızı; tooltip'i hangi seviyeyi istediğini söylüyor. Sekmelerin altındaki "Sadece seviyemin yettikleri" bunları
  gizliyor ve kaçını gizlediğini yazıyor.

## 0.2.39

- **Missing recipes by item type.** Under All · Trainer · Vendor · Drop · Quest, a second row picks what the recipe
  makes: Weapon, Head, Shoulder, Chest, Wrist, Hands, Waist, Legs, Feet, Back, Off hand, Jewelry or Other, each with
  how many there are; only the groups a profession has show, and none at all where nothing is worn (Cooking, First
  Aid, Alchemy). Enchanting's enchants go by the slot they enchant. In every crafting profession.

**Türkçe**

- **Eksik tarifler eşya türüne göre.** Hepsi · Eğitmen · Satıcı · Düşen · Görev'in altında ikinci bir sıra tarifin yaptığı
  şeyi seçiyor: Silah, Kafa, Omuz, Göğüs, Bilek, Eller, Bel, Bacak, Ayak, Sırt, Yan el, Takı ya da Diğer, her birinde
  kaç tane olduğuyla; sadece mesleğin sahip olduğu gruplar çıkıyor, giyilen bir şey yoksa sıra hiç çıkmıyor (Aşçılık,
  İlk yardım, Simya). Büyücülük'te büyüler büyüledikleri yuvaya göre. Bütün üretim mesleklerinde.

## 0.2.38

- **Missing recipes fits the smallest window.** Its three switches ran into each other and past the page's edge when
  the window was small; they now go under the title, on as many lines as they need.
- **Resizing the window stays smooth.** The pages laid themselves out on every frame while you dragged the corner,
  the guide working out its whole way each time; they now wait until you stop, and the guide keeps its way until
  something it depends on changes.
- **Smelting says how many smelts, and what comes first.** Smelt Bronze makes two bars, so "smelt 88" meant 88 bars
  from 44 smelts; it now says "smelt 44 (×2: 88)" and which smelts it needs first ("first Copper Bar 16, Tin Bar 30").
  Only the smelts you know count (until the smelting window has been open once, only Smelt Copper).
- **The guide's gold is what you pay.** A step showed its cost less what the products sell back to a vendor for, so
  "1g 68s" for Green Iron Bracers meant 5g 10s to buy and 3g 42s back once all 30 were sold. Steps and the summary
  now show what the reagents and the trainer cost; what selling them brings back is shown beside it.
- **Where to learn Expert and Artisan.** The guide said a trainer in any capital teaches the next rank; only a few
  teach Expert (at character level 20) and Artisan (at 35). The guide's step now names the nearest of them, its zone
  and the level, lists them all and points the arrow there ("Show the way"); the profession page and the panel beside
  the profession window say who it is at the cap, and Missing recipes lists them under the rank. For every crafting
  profession (Blacksmithing's Expert: Bengus Deepforge in Ironforge, Saru Steelfury in Orgrimmar, Brikk Keencraft in
  Booty Bay; its Artisan: Brikk Keencraft).
- **Queue the smelting in one click.** In the Queue tab, "Queue the smelting" adds every smelt the list counts on, the
  ore's first, under "Smelting first"; Craft next in the smelting window does them in order. Clear takes them too.

**Türkçe**

- **Eksik tarifler en küçük pencereye sığıyor.** Pencere küçükken üç anahtarı birbirine ve sayfanın kenarından taşıyordu;
  artık başlığın altına, gerektiği kadar satıra iniyorlar.
- **Pencereyi boyutlandırmak akıcı.** Köşeyi sürüklerken sayfalar her karede kendini yeniden diziyordu, rehber de her
  seferinde bütün yolu hesaplıyordu; artık bırakınca diziliyorlar, rehber de dayandığı bir şey değişene kadar yolu
  saklıyor.
- **Eritme kaç kez eriteceğini ve önce ne gerektiğini söylüyor.** Smelt Bronze iki külçe yapar; "88 tanesini erit" 44
  eritmeden 88 külçe demekti. Artık "44 kez erit (×2: 88)" ve önce hangi eritmelerin gerektiğini yazıyor ("önce Copper
  Bar 16, Tin Bar 30"). Sadece bildiğin eritmeler sayılıyor (eritme penceresi bir kez açılana kadar sadece Smelt Copper).
- **Rehberdeki altın ödediğin altın.** Adım, maliyetinden ürünün satıcıya satışından döneni düşüyordu; Green Iron
  Bracers'ta "1g 68s" aslında 5g 10s alım ve 30'unu satınca 3g 42s geri demekti. Adımlar ve özet artık malzeme ve eğitmen
  maliyetini gösteriyor; satınca geri geleni yanında.
- **Uzman ve Usta nereden öğrenilir.** Rehber sonraki rütbeyi her başkentteki eğitmenin öğrettiğini söylüyordu; Uzman'ı
  (karakter seviyesi 20) ve Usta'yı (35) sadece birkaç eğitmen öğretir. Rehberin adımı artık en yakınını, bölgesini ve
  seviyeyi söylüyor, hepsini listeliyor ve oku oraya çeviriyor ("Yolu göster"); meslek sayfası ve meslek penceresinin
  yanındaki panel sınırdayken kim olduğunu söylüyor, Eksik tarifler de rütbenin altında onları listeliyor. Bütün üretim
  mesleklerinde (Demircilik Uzman: Ironforge'da Bengus Deepforge, Orgrimmar'da Saru Steelfury, Booty Bay'de Brikk
  Keencraft; Usta: Brikk Keencraft).
- **Eritmeleri tek tıkla kuyruğa ekle.** Kuyruk sekmesinde "Eritmeleri kuyruğa ekle" listenin dayandığı bütün eritmeleri,
  önce cevherdekileri, "Önce eritme" başlığı altına ekliyor; eritme penceresinde Sıradakini yap onları sırayla yapıyor.
  Temizle onları da siliyor.

## 0.2.37

- **"Craft 20 and you are at 85" now holds.** The guide gave the average number of crafts; on a yellow or green
  recipe that gets you to the end of the step only about 6 times in 10, so many players stopped a point or two short.
  Every step now asks for enough crafts to get there 9 times in 10 (a few more on yellow and green recipes, none
  more on orange), and the current step says how many are often enough. The shopping list and costs follow.
- **Shift shows what you gain and lose.** Under the item you wear, Shift lists the stat changes as the game does
  (damage per second, the primary stats, armor and the rest; gains green, losses red), for every recipe in Missing
  recipes, plans and patterns from vendors and drops included, and in Items.
- **Ore you can smelt counts.** If you have Mining, the Queue and Shopping lists count the ore in your bags and bank
  against the bars you need ("smelt 10 from your ore"), Bronze from Copper and Tin Ore too, so the missing count, its
  cost and the Auctionator list only ask for the rest.

**Türkçe**

- **"20 tane yap, 85 olursun" artık tutuyor.** Rehber ortalama yapım sayısını veriyordu; sarı ya da yeşil bir tarifte
  bu, adımın sonuna 10'da 6 kez ulaştırıyordu, birçok oyuncu bir iki puan geride kalıyordu. Artık her adım 10'da 9 kez
  sona ulaştıracak kadar yapım istiyor (sarı ve yeşilde birkaç fazla, turuncuda hiç), şu anki adım çoğu zaman kaçının
  yettiğini de söylüyor. Alışveriş listesi ve maliyetler de buna göre.
- **Shift ne kazanıp ne kaybettiğini gösteriyor.** Giydiğin eşyanın altında Shift, stat değişikliklerini oyunun
  yaptığı gibi listeliyor (saniye başı hasar, ana statlar, zırh ve diğerleri; kazanç yeşil, kayıp kırmızı). Eksik
  tarifler'deki her tarifte, satıcı ve düşen plan ve kalıplar dahil, ve Eşyalar'da.
- **Eritebileceğin cevher sayılıyor.** Madencilik'in varsa Kuyruk ve Alışveriş listesi çantandaki ve bankandaki cevheri
  lazım olan külçelerden düşüyor ("10 tanesini cevherinden erit"); Bronze da Copper ve Tin cevherinden. Eksik sayısı,
  fiyatı ve Auctionator listesi sadece gerisini istiyor.

## 0.2.36

- **Recommended goes to 300 in every crafting profession.** Alchemy, Enchanting, Engineering, Leatherworking,
  Tailoring and Cooking now have a recommended recipe in every range, on Forever's own skill ranges (Forever's
  "Discolored" healing potions included). Recipes from vendors, drops and quests count once you know them.

**Türkçe**

- **Önerilen her üretim mesleğinde 300'e kadar.** Simya, Büyücülük, Mühendislik, Deri işçiliği, Terzilik ve Aşçılık
  artık her aralıkta önerilen bir tarif gösteriyor, Forever'ın kendi beceri aralıklarıyla (Forever'ın "Discolored"
  iyileştirme iksirleri dahil). Satıcıdan, düşmeyle ya da görevle gelen tarifler, biliyorsan, sayılıyor.

## 0.2.35

- **Shift compares on plans and patterns, too.** In Missing recipes, Shift on a recipe from a vendor or a drop
  ("Plans: …") compares what it makes with what you wear; before, it compared the recipe item and showed nothing.

**Türkçe**

- **Shift planlarda ve kalıplarda da kıyaslıyor.** Eksik tarifler'de satıcıdan ya da düşmeyle gelen bir tarifte
  ("Plans: …") Shift, tarifin yaptığı eşyayı giydiğinle kıyaslıyor; önce tarif eşyasını kıyaslıyor, bir şey göstermiyordu.

## 0.2.34

- **Blacksmithing's Recommended way goes to 300.** The well-known route on Forever's skill ranges: stones, copper and
  bronze belts and bracers, the grinding stones later recipes need, green iron, golden scale, heavy mithril and the
  steel helm. From 245 the Thorium and Imperial Plate plans count once you know them.
- **No step asks for dozens of crafts for a few points.** A recipe that has nearly turned grey is not chosen while a
  recipe with a fair chance of a point is there (both in Cheapest and in Recommended).
- **Hold Shift to compare.** On an item's tooltip in Missing recipes and Items, Shift shows what you wear in that
  slot beside it (both rings or trinkets).

**Türkçe**

- **Demircilik'in Önerilen yolu 300'e kadar.** Bilinen yol, Forever'ın beceri aralıklarıyla: taşlar, bakır ve bronz
  kemer ve bilezikler, sonraki tariflerin istediği bileği taşları, green iron, golden scale, heavy mithril ve steel
  helm. 245'ten sonra Thorium ve Imperial Plate planları, biliyorsan, sayılıyor.
- **Hiçbir adım birkaç puan için onlarca yapım istemiyor.** Neredeyse griye dönmüş bir tarif, puan şansı makul bir
  tarif varken seçilmiyor (En ucuz'da da Önerilen'de de).
- **Kıyaslamak için Shift.** Eksik tarifler ve Eşyalar'daki eşya ipucunda Shift, o yuvada giydiğini yanında gösteriyor
  (yüzük ve tılsımda ikisini).

## 0.2.33

- **The guide no longer asks for dozens of crafts.** 0.2.32 counted what products sell back for when it chose a
  recipe, so a nearly grey recipe whose product sells back almost all of its cost looked cheap: 69 knives for 5
  points. It chooses by what you buy again; what sells back is still shown.
- **The panel beside the profession window and the guide agree.** Both rank recipes by the same odds of a point
  (from each recipe's skill range, not only its colour) and the same prices, so they show the same recipes.
- **A Queue button on every step.** Clicking a step's row does nothing now; its "Queue 69" button adds it, then
  says "In the queue" until the recipe leaves the queue, so a step is not queued twice by accident.

**Türkçe**

- **Rehber artık onlarca yapım istemiyor.** 0.2.32 tarif seçerken ürünün satıcıya satışından döneni sayıyordu; ürünü
  maliyetinin neredeyse tamamına satılan, griye yakın bir tarif ucuz görünüyordu: 5 puan için 69 bıçak. Seçim yine
  satın aldığına göre; satıştan dönen yine gösteriliyor.
- **Meslek penceresinin yanındaki panel ile rehber aynı şeyi söylüyor.** İkisi de tarifleri aynı puan olasılığıyla
  (sadece renginden değil, tarifin beceri aralığından) ve aynı fiyatlarla sıralıyor; aynı tarifleri gösteriyorlar.
- **Her adımda Kuyruğa düğmesi.** Adımın satırına tıklamak artık bir şey yapmıyor; "Kuyruğa 69" düğmesi ekliyor,
  sonra tarif kuyruktan çıkana kadar "Kuyrukta" yazıyor; bir adım yanlışlıkla iki kez eklenmiyor.

## 0.2.32

- **Queue any step of the guide.** Hover a step under the current one: "Queue 11" shows on the right; click it and
  the caption says how many wait. Queue the steps up to where you want to go, one after another.
- **The Queue tab adds up the reagents.** Under the queued crafts: every reagent the queue needs, what your bags and
  bank hold, what is missing and what that costs. "Send to Auctionator" makes one shopping list of the missing ones.
- **"Craft next" counts down as you craft.** The count goes down by one with each craft, also when the game reports
  the craft under another ID, and a second click no longer counts each craft twice.
- **The guide really is the cheapest way.** It now picks by what a craft costs after its products are sold back to
  a vendor, pays a trainer's price only once (it was counted again past a rank's cap), and leaves out a trainer
  recipe when the way is cheaper without it. A way that stops (Blacksmithing at 285) says where it stops.
- **One price for both guides.** The panel beside the profession window and the guide in CraftBuddy's window count
  a reagent the same way: the cheaper of the vendor and the auction house, else an estimate marked "≈".
- **Three ways to level:** Cheapest (the default, now purely the cheapest), Recommended (the recipes an experienced
  player would pick, where they give points) and I gather.
- **No more empty boxes** next to reagents: the marks are icons now, in both themes.

**Türkçe**

- **Rehberin her adımını kuyruğa ekle.** Şu anki adımın altındaki bir adımın üstüne gel: sağda "11 tanesini kuyruğa
  ekle" çıkar; tıkla, altyazı kaç tane beklediğini söyler. Gitmek istediğin yere kadar adımları sırayla ekle.
- **Kuyruk sekmesi malzemeyi topluyor.** Kuyruktaki tariflerin altında: kuyruğun bütün malzemesi, çantanda ve
  bankanda olan, eksik olan ve eksiğin fiyatı. "Auctionator'a gönder" eksiklerden tek bir alışveriş listesi yapar.
- **"Sıradakini yap" yaptıkça azalıyor.** Her yapımda sayı bir azalır; oyun yapımı başka bir kimlikle bildirse de.
  Düğmeye ikinci kez basmak artık her yapımı iki kez saymıyor.
- **Rehber gerçekten en ucuz yolu gösteriyor.** Artık ürünün satıcıya satışından döneni düşerek seçiyor, eğitmen
  fiyatını bir kez sayıyor (rütbe sınırından sonra tekrar sayılıyordu) ve onsuz yol daha ucuzsa eğitmen tarifini
  almıyor. Bir yerde biten yol (Demircilik 285'te) nerede bittiğini söylüyor.
- **İki rehber, tek fiyat.** Meslek penceresinin yanındaki panel ve CraftBuddy penceresindeki rehber malzemeyi aynı
  sayıyor: satıcı ile müzayededen ucuz olanı, yoksa "≈" işaretli bir tahmin.
- **Üç yol:** En ucuz (varsayılan, artık saf en ucuz), Önerilen (deneyimli bir oyuncunun seçeceği tarifler, puan
  verdikleri yerde) ve Kendim toplarım.
- **Malzemelerin yanında boş kutu yok:** işaretler artık ikon, iki temada da.

## 0.2.31

- **Change layer accepts your friend's invite by itself again.** The game could show its "accept the invite?" window
  and CraftBuddy then said "did not invite you": it knew the friend only by an ID the game gave differently. It now
  also knows them by name. If you accept an invite yourself while a layer change waits, the change goes on, and an
  invite from someone else says who it came from.
- **A friend on another realm gets your invite.** A layer request from a guild member the guild roster did not list
  (another realm, a roster not loaded yet) was dropped without an answer; now it is answered.
- **One mark on veins, herbs and quest objects.** The object in front showed CraftBuddy's glow in the middle and the
  game's own icon above it. While the glow is on the object, the game's icon there is hidden; it still marks the
  object when no glow can be shown.

**Türkçe**

- **Katman değiştir arkadaşının davetini yine kendisi kabul ediyor.** Oyun "daveti kabul et?" penceresini açabiliyor,
  CraftBuddy de "davet göndermedi" diyordu: arkadaşını sadece oyunun farklı verdiği bir kimlikle tanıyordu. Artık
  adıyla da tanıyor. Katman değişikliği beklerken daveti kendin kabul edersen değişiklik sürüyor; başka birinin daveti
  kimden geldiğini söylüyor.
- **Başka realm'deki arkadaşına davet gidiyor.** Lonca listesinde görünmeyen (başka realm, liste henüz yüklenmemiş)
  bir lonca üyesinin katman isteği cevapsız kalıyordu; artık cevaplanıyor.
- **Maden, bitki ve görev nesnesinde tek işaret.** Öndeki nesnede ortada CraftBuddy'nin ışığı, üstünde de oyunun
  kendi ikonu çıkıyordu. Işık nesnenin üzerindeyken oradaki oyun ikonu gizleniyor; ışık gösterilemezse nesneyi yine
  oyunun ikonu işaretliyor.

## 0.2.30

- **Game bars (Conveniences › Game).** Hide the game's own bars, or show them only while your mouse is over them:
  the stance bar, the pet bar, the bag bar, the micro menu, the XP and reputation bar, the quest tracker and the
  minimap's zoom buttons, clock and calendar button. Each one is Shown, On hover, Hidden in combat or Hidden. A hidden
  bar takes no clicks, but its key bindings still work; Edit Mode shows every bar so you can move it. Off until you
  switch the card on. `/craftbuddy debug bars` says which frame each bar is.
- **On hover stays hidden.** In Nestie a bar "on hover" sometimes stayed visible with the mouse nowhere near it: the
  game sets the bar's opacity itself after a loading screen or when leaving Edit Mode. CraftBuddy now notices that and
  hides the bar again at once.

**Türkçe**

- **Oyun çubukları (Kolaylıklar › Oyun).** Oyunun kendi çubuklarını gizle ya da sadece fare üstündeyken göster: duruş
  çubuğu, pet çubuğu, çanta çubuğu, mikro menü, XP ve itibar çubuğu, görev takipçisi ve minimap'in yakınlaştırma
  düğmeleri, saati ve takvim düğmesi. Her biri Görünür, Fare üstünde, Savaşta gizli ya da Gizli. Gizli çubuk
  tıklanmaz ama kısayol tuşları çalışır; Edit Mode'da bütün çubuklar görünür, taşıyabilirsin. Kartı açana kadar
  kapalı. `/craftbuddy debug bars` her çubuğun hangi frame olduğunu yazar.
- **Fare üstünde artık gizli kalıyor.** Nestie'de "fare üstünde" bir çubuk bazen fare yanında yokken de görünür
  kalıyordu: oyun yükleme ekranından sonra ya da Edit Mode'dan çıkınca çubuğun opaklığını kendisi ayarlıyor.
  CraftBuddy artık bunu fark edip çubuğu hemen yeniden gizliyor.

## 0.2.29

- **Sound follows your device: leaving a party no longer restarts the sound.** Leaving (or joining) a group could
  still say "Your sound device changed" and freeze the game for a moment. The game sends its device events then too,
  sometimes a few seconds late or more than one kind; CraftBuddy now passes over every device event within 10 seconds
  of a group or voice channel change, and notices the change even when the game sends no group event. A real switch
  at any other time is followed as before. `/craftbuddy debug audio` lists the last device and group events.

**Türkçe**

- **Ses cihazını izleme: gruptan çıkınca ses artık yeniden başlamıyor.** Gruptan çıkınca (ya da girince) hâlâ "Ses
  cihazın değişti" deyip oyun bir an donabiliyordu. Oyun o anda da cihaz olayı gönderiyor, bazen birkaç saniye geç ya
  da birden fazla türde; CraftBuddy artık bir grup ya da sesli sohbet kanalı değişiminin 10 saniye çevresindeki bütün
  cihaz olaylarını yok sayıyor, oyun grup olayı göndermese bile değişimi fark ediyor. Başka bir zamandaki gerçek
  cihaz değişimi eskisi gibi izleniyor. `/craftbuddy debug audio` son cihaz ve grup olaylarını listeliyor.

## 0.2.28

- **Directions walk the real way between zones.** A route walked in a straight line from one zone to another, over
  seas and mountain ranges: from Stormwind to Shadowfang Keep it walked from Menethil Harbor straight to Silverpine
  Forest. Walking between zones now goes through the roads, passes, bridges and tunnels between them (Thandol Span,
  Dun Algaz, the Great Lift, Talondeep Path, Timbermaw Hold …), so boats and flights win where they should: Stormwind
  → Shadowfang Keep is now the boat to Auberdine, the boat to Southshore and a short walk. Nobody walks to or from
  Teldrassil any more. On a long way round the arrow leads to the next pass first ("Walk · Thandol Span").

**Türkçe**

- **Yol tarifi bölgeler arasında gerçek yoldan yürütüyor.** Rota bir bölgeden ötekine dümdüz, denizlerin ve
  dağların üstünden yürütüyordu: Stormwind'den Shadowfang Keep'e Menethil Harbor'dan Silverpine'a dümdüz yürü
  diyordu. Bölgeler arası yürüme artık aradaki yollardan, geçitlerden, köprülerden ve tünellerden geçiyor (Thandol
  Span, Dun Algaz, Great Lift, Talondeep Path, Timbermaw Hold …); böylece gemi ve uçuş gereken yerde kazanıyor:
  Stormwind → Shadowfang Keep artık Auberdine gemisi, Southshore gemisi ve kısa bir yürüyüş. Teldrassil'e ya da
  oradan yürümek yok. Uzun dolanmada ok önce sıradaki geçidi gösteriyor ("Yürü · Thandol Span").

## 0.2.27

- **Change layer: the invite reaches your friend.** A friend's name could come in a form the game cannot invite by
  ("Cannot find player 'Name Surname-Realm'"). CraftBuddy now sends the name the game invites you by, and the host
  tries shorter forms of it when the game cannot find one. When none works, both sides are told. The invite is
  recognised by the friend's character ID, not only by name. Both of you need 0.2.27.

**Türkçe**

- **Katman değiştir: davet arkadaşına ulaşıyor.** Arkadaşının adı oyunun davet edemediği bir biçimde gelebiliyordu
  ("Cannot find player 'Ad Soyad-Realm'"). CraftBuddy artık oyunun seni davet ettiği adı gönderiyor; ev sahibi, oyun
  bulamazsa adın daha kısa biçimlerini deniyor. Hiçbiri olmazsa iki tarafa da söyleniyor. Davet, sadece adla değil
  arkadaşının karakter kimliğiyle de tanınıyor. İkinizde de 0.2.27 olmalı.

## 0.2.26

- **Change layer menu:** friends on your own layer are listed too, greyed out: "name - Layer 1 (your layer)". Only
  friends on another layer can be clicked.

**Türkçe**

- **Katman değiştir menüsü:** senin katmanındaki arkadaşlar da sönük olarak listeleniyor: "ad - Katman 1 (senin
  katmanın)". Sadece başka katmandaki arkadaşlara tıklanabilir.

## 0.2.25

- **Turkish letters on the game's tooltips:** CraftBuddy's lines on the flight map ("Uçuş: ~1 dk 10 sn"), on items
  and on players drew ş, ğ and İ as boxes. Those lines now use a font that has them; the game's own lines are
  untouched.

**Türkçe**

- **Oyunun tooltip'lerinde Türkçe harfler:** CraftBuddy'nin uçuş haritasındaki ("Uçuş: ~1 dk 10 sn"), eşyalardaki
  ve oyunculardaki satırları ş, ğ ve İ harflerini kutu olarak çiziyordu. Bu satırlar artık o harfleri çizen bir
  fontla yazılıyor; oyunun kendi satırlarına dokunulmuyor.

## 0.2.24

- **New: Layers** (Social > Layers). See which layer you are on, read from the NPCs around you. It also shows on the
  info bar, as the new Layer element.
  - A chat line tells you when your layer changes.
  - Friends and guild members who use CraftBuddy share their layers with you. Their layer shows on the Layers page
    and on their player tooltip. Battle.net friends count too. It is sent as hidden addon messages, never in chat.
  - **Change layer:** right-click the CraftBuddy button > Change layer > `name - Layer 3`. It lists friends in your
    zone on another layer. Your friend invites you and CraftBuddy accepts it. Once you are on the new layer, you leave
    the group.
  - On by default; every part can be turned off on the Layers page.

**Türkçe**

- **Yeni: Katmanlar** (Sosyal > Katmanlar). Çevrendeki NPC'lerden okunan katmanını gör. Bilgi çubuğunda da görünür
  (yeni Katman öğesi).
  - Katmanın değişince sohbete bir satır yazılır.
  - CraftBuddy kullanan arkadaşların ve lonca üyelerin katmanlarını seninle paylaşır. Katmanları Katmanlar sayfasında
    ve oyuncu tooltip'lerinde görünür. Battle.net arkadaşları da dahil. Gizli addon mesajıyla gider, sohbette görünmez.
  - **Katman değiştir:** CraftBuddy düğmesine sağ tıkla > Katman değiştir > `ad - Katman 3`. Bölgende başka
    katmandaki arkadaşların listelenir. Arkadaşın seni davet eder, CraftBuddy kabul eder. Yeni katmana geçince gruptan
    ayrılırsın.
  - Varsayılan açık; her parçası Katmanlar sayfasından kapatılabilir.

## 0.2.23

- **Two themes: Modern and Classic.** Classic draws CraftBuddy with the game's own frames: the metal window frame on
  the dark rock, gold titles and labels in the game's font, red buttons, check boxes, the game's dropdowns, menus and
  settings list. Modern is the look you know. Pick one on the first login (after the language), in Settings > General >
  Theme, or with `/craftbuddy theme classic`. It changes at once, no reload.

**Türkçe**

- **İki tema: Modern ve Klasik.** Klasik, CraftBuddy'yi oyunun kendi çerçeveleriyle çizer: koyu kaya üstünde metal
  pencere çerçevesi, oyunun fontuyla altın başlıklar ve etiketler, kırmızı düğmeler, onay kutuları, oyunun açılır
  kutuları, menüleri ve ayar listesi. Modern bildiğin görünüm. İlk girişte (dilden sonra), Ayarlar > Genel > Tema'dan
  ya da `/craftbuddy theme classic` ile seç. Hemen değişir, yeniden yükleme gerekmez.

## 0.2.22

- **Routes after a flight:** landing moves the route on to the next step. Sometimes it kept saying "Fly" until Plan
  again: the game still said "on the flight" for a moment as control came back.

**Türkçe**

- **Uçuştan sonra yol tarifi:** iniş rotayı bir sonraki adıma geçiriyor. Bazen "Plan again"e kadar "Uç" demeye devam
  ediyordu: kontrol geri gelirken oyun bir an hâlâ "uçuşta" diyordu.

## 0.2.21

- **Missing recipes: Sort by upgrade** (off by default): the biggest upgrade comes first. The next rank's book or quest
  stays on top; recipes without a percentage follow in their usual order. Shown while Pawn or ForeverGear is there.

**Türkçe**

- **Eksik tarifler: Yükseltmeye göre sırala** (varsayılan kapalı): en büyük yükseltme en üstte. Sıradaki rütbenin kitabı
  ya da görevi yine en üstte kalır; yüzdesi olmayanlar her zamanki sırasıyla altta. Pawn ya da ForeverGear yüklüyken
  görünür.

## 0.2.20

- **Material tooltips:** the ore a guide's bars are smelted from says so: "Blacksmithing guide: 900 more Copper Bar
  needed · smelt 900 of these" on Copper Ore, two steps deep (Bronze Bar → Copper and Tin Bar → their ores).

**Türkçe**

- **Malzeme tooltip'leri:** rehberin istediği barların eritildiği cevher bunu söylüyor: Copper Ore'da "Blacksmithing
  rehberi: 900 tane daha Copper Bar gerekli · bundan 900 tane erit", iki adıma kadar (Bronze Bar → Copper ve Tin Bar →
  cevherleri).

## 0.2.19

- **Missing recipes:** plans seen at a vendor (Merchant's Favor and others) show the icon of the item they make and
  its upgrade percentage, as the other recipes do.

**Türkçe**

- **Eksik tarifler:** satıcıda görülen planlar (Merchant's Favor ve diğerleri) ürettikleri eşyanın ikonunu ve yükseltme
  yüzdesini gösteriyor, diğer tarifler gibi.

## 0.2.18

- **Routes take the Deeprun Tram** between Stormwind and Ironforge (Alliance). Stormwind to Loch Modan no longer walks
  over the mountains: tram to Ironforge, then on.
- **Route card:** a step from where you stand says "Here", not "?".
- **Teldrassil portal:** routes between Rut'theran Village and Darnassus step through the portal instead of walking up
  the tree.

**Türkçe**

- **Yol tarifi Deeprun Tram'i kullanıyor**: Stormwind ↔ Ironforge (Alliance). Stormwind'den Loch Modan'a artık dağların
  üstünden yürümüyor: tram ile Ironforge, sonra devam.
- **Rota kartı:** bulunduğun yerden başlayan adım "?" değil "Buradan" diyor.
- **Teldrassil portalı:** Rut'theran Village ile Darnassus arası rota ağaca tırmanmıyor, portaldan geçiyor.

## 0.2.17

- **Quest rewards:** with no upgrade among them, the reward that sells for most gets its gold coin again even when Pawn
  or ForeverGear does not answer for one of them (it waited for that answer forever).

**Türkçe**

- **Görev ödülleri:** aralarında yükseltme yokken, Pawn ya da ForeverGear birine cevap vermese de en pahalı ödüle altın
  para yine konuyor (o cevabı sonsuza kadar bekliyordu).

## 0.2.16

- **Items tab** on Fishing, Mining, Herbalism and Skinning: the gear, lures and glove enchantments that raise the
  profession, how much each adds, where to get it (vendor, quest, drop, who crafts it) and an arrow to go there.
  Hover a row for the game's item tooltip. What you already have says so. Forever's own gear (Miner's Workgloves,
  Master Angler's Fishing Hat...) shows its bonus from its tooltip; where it drops is not in the data yet.
- **Items learned from tooltips:** any item whose tooltip says it helps a profession (smelting faster, +Mining...) is
  remembered once you see its tooltip and joins that profession's Items tab with what it says.

**Türkçe**

- **Eşyalar sekmesi** Balıkçılık, Madencilik, Bitki Toplama ve Deri Yüzme'de: mesleği artıran ekipman, yem ve eldiven
  enchant'ları, her birinin ne kadar artırdığı, nereden alındığı (satıcı, görev, düşüş, kim üretiyor) ve oraya giden ok.
  Satırın üstüne gelince oyunun eşya tooltip'i. Sende olan "Sende var" der. Forever'a özel ekipman (Miner's Workgloves,
  Master Angler's Fishing Hat...) bonusunu tooltip'inden gösterir; nereden düştüğü henüz verimizde yok.
- **Tooltip'ten öğrenilen eşyalar:** tooltip'i bir mesleğe yardım ettiğini söyleyen her eşya (daha hızlı eritme,
  +Mining...) tooltip'ini gördüğün an hatırlanır ve o mesleğin Eşyalar sekmesine yazdığı satırla eklenir.

## 0.2.15

- **Quest objects** get the game's icon: an object a quest in your log asks for is known by its name, not only by
  the cursor (most showed the pick-up hand and counted as a chest).
- **Gather key** works on veins, herbs and chests only, not on quest objects: there may be a fight or a skill to use
  around one.
- **Volume while fishing** goes from 0 to 100%.
- **Settings → Features:** a description no longer floats in empty space when the window is narrow; a narrow window
  shows one column.
- **Combat:** with Enchanting, an open CraftBuddy window steps aside as a fight starts (it could not close in combat:
  "Interface action failed") and comes back after it.
- **Alt + click to disenchant** says the value only while "Disenchant value on tooltips" is on.
- **Missing recipes** shows Artisan's quest too, under Expert's book.

**Türkçe**

- **Görev nesneleri** oyunun ikonunu alıyor: görev günlüğündeki bir görevin istediği nesne sadece imleçten değil,
  adından da tanınıyor (çoğu "eline al" imlecini gösteriyordu ve sandık sayılıyordu).
- **Toplama tuşu** sadece maden, bitki ve sandıkta çalışıyor, görev nesnesinde değil: çevresinde savaş ya da
  kullanılacak bir yetenek olabilir.
- **Balık tutarken ses** %0 ile %100 arasında.
- **Ayarlar → Özellikler:** pencere darken açıklama artık boşluğun ortasında kalmıyor; dar pencerede tek sütun.
- **Savaş:** Enchanting varken açık CraftBuddy penceresi savaş başlarken kenara çekiliyor (savaşta kapanamıyordu:
  "Interface action failed") ve savaş bitince geri geliyor.
- **Alt + tıkla disenchant** değeri sadece "Tooltip'te disenchant değeri" açıkken gösteriyor.
- **Eksik tarifler** Expert kitabının altında Artisan görevini de gösteriyor.

## 0.2.14

- **Disenchant value on tooltips** has its own switch (Settings → Features), off by default, for every character with
  or without Enchanting. "Material and recipe tooltips" no longer adds it.
- **Gathering glows:** the Ore veins, Herbs, Quest objects and Chests switches now also hide the game's pick or flower
  icon over that kind (it showed on herbs with Herbs off). Over a mailbox, a door or a creature the icon is the game's
  as before.
- **Guide:** at a rank no trainer teaches, the step says so: "Learn Expert from Expert Cookbook" (Cooking, First Aid)
  and "Learn Artisan with a quest". Missing recipes shows who sells or gives it.
- **Missing recipes:** beside a weapon's or armor's name, the upgrade percentage Pawn or ForeverGear shows on its
  tooltip, green or red. "Hide upgrade %" at the top takes it away.
- **Sound follows the output device:** a switch soon after the last one is no longer missed.
- **Health bars on lootable corpses:** CraftBuddy no longer makes a lootable corpse in front show its empty health
  bar. The gathering glows don't touch nameplate options any more; the skinning mark only while a corpse to skin is
  in front.

**Türkçe**

- **Tooltip'te disenchant değeri** artık kendi anahtarında (Ayarlar → Özellikler), varsayılan kapalı, Enchanting'i olsun
  olmasın her karakterde. "Malzeme ve tarif tooltip'leri" onu artık eklemiyor.
- **Toplama ışıltıları:** Maden damarları, Bitkiler, Görev nesneleri ve Sandıklar anahtarları artık o türün üstündeki
  oyunun kazma ya da çiçek ikonunu da gizliyor (Bitkiler kapalıyken bitkide çıkıyordu). Posta kutusu, kapı ya da
  yaratıkta ikon eskisi gibi oyunun.
- **Rehber:** eğitmenin öğretmediği rütbede adım bunu söylüyor: "Expert rütbesini Expert Cookbook ile öğren" (Aşçılık, İlk
  Yardım) ve "Artisan rütbesini bir görevle öğren". Kimin sattığı ya da verdiği Eksik tarifler'de.
- **Eksik tarifler:** silah ya da zırhın adının yanında Pawn ya da ForeverGear'ın tooltip'inde gösterdiği yükseltme
  yüzdesi, yeşil ya da kırmızı. Üstteki "Yükseltme %'sini gizle" kaldırır.
- **Ses çıkış cihazını izler:** bir öncekinden kısa süre sonra yapılan geçiş artık kaçmıyor.
- **Ganimetli cesetlerde can barı:** CraftBuddy önündeki ganimetli cesedin boş can barını artık göstermiyor. Toplama
  ışıltıları nameplate ayarlarına artık dokunmuyor; deri yüzme işareti sadece önünde yüzülecek bir ceset varken.

## 0.2.13

- **Gathering glows after a fight:** the icon no longer goes missing after a fight (in a mine, say) until a /reload.
  The game options CraftBuddy held again as the fight ended were put back by mistake; fishing and the skinning mark
  had the same problem.
- **Show in combat** (Glows card, off by default): the glow and the game's icon stay during a fight. The gather key
  never gathers in combat.

**Türkçe**

- **Dövüşten sonra toplama ışıltıları:** bir dövüşten sonra (madende mesela) ikon artık /reload'a kadar kaybolmuyor.
  CraftBuddy'nin savaş bitince tekrar tuttuğu oyun ayarları yanlışlıkla geri alınıyordu; balık ve deri yüzme işaretinde
  de aynı sorun vardı.
- **Savaşta da göster** (Işıltılar kartı, varsayılan kapalı): ışık ve oyunun ikonu savaşta da kalır. Toplama tuşu
  savaşta hiç toplamaz.

## 0.2.12

- **Gather key** (Glows card, none by default): a key of your choice gathers the vein or herb in front while one is
  there: one press, one swing, no aiming. The rest of the time the key does what you bound to it. Holding it does not
  repeat: the game wants a press per swing.

**Türkçe**

- **Toplama tuşu** (Işıltılar kartı, varsayılan yok): seçtiğin tuş önünde bir maden ya da bitki varken onu toplar: bir
  basış bir kazma, nişan almadan. Başka zamanlarda tuş ona atadığın şeyi yapar. Basılı tutmak tekrarlamaz: oyun her
  kazma için bir basış ister.

## 0.2.11

- **Gathering glows: Wide angle** (on by default): the ore vein or herb is found beside and behind you too, not only
  where you look. The interact key then goes to that one as well; turn it off on the Glows card if it picks the wrong
  one among close nodes.

**Türkçe**

- **Toplama ışıltıları: Geniş açı** (varsayılan açık): maden ya da bitki sadece baktığın yerde değil, yanında ve
  arkanda da bulunur. Etkileşim tuşu da ona gider; yan yana olanlarda yanlışını seçerse Işıltılar kartından kapat.

## 0.2.10

- **Gathering glows:** the ore vein or herb in front is found from up to 60 yards while glows run (it was only up
  close), so its icon shows from afar. The interact key still works only within reach.

**Türkçe**

- **Toplama ışıltıları:** ışıltılar açıkken öndeki maden ya da bitki 60 yarda kadar uzaktan bulunur (önce sadece çok
  yakından), ikonu uzaktan görünür. Etkileşim tuşu yine sadece erişimde çalışır.

## 0.2.9

- **Gathering glows:** on Forever the ore vein or herb in front gets no nameplate, so the glow has nothing to hang on.
  While glows run, the game's own interact icon now marks it (a pick over ore, a flower over herbs). The friendly
  nameplate options from 0.2.8 are no longer touched. `/craftbuddy debug nameplates` lists the client's nameplate,
  soft target and outline options with their values.

**Türkçe**

- **Toplama ışıltıları:** Forever'da öndeki maden ya da bitki nameplate almıyor, ışık asılacak yer yok. Işıltılar
  açıkken artık oyunun kendi etkileşim ikonu onu işaretliyor (madende kazma, bitkide çiçek). 0.2.8'deki dost nameplate
  ayarlarına artık dokunulmuyor. `/craftbuddy debug nameplates` istemcinin nameplate, soft target ve outline
  ayarlarını değerleriyle listeler.

## 0.2.8

- **Gathering glows:** while they run, friendly nameplates are held on (friendly NPCs' off), so the ore vein or herb in
  front gets the nameplate its glow hangs on. Everything goes back when the glows stop or a fight starts.
  `/craftbuddy debug glows` prints the four options.

**Türkçe**

- **Toplama ışıltıları:** çalışırken dost nameplate'leri açık tutulur (dost NPC'lerinki kapalı), böylece öndeki maden
  ya da bitki ışığın asıldığı nameplate'i alır. Işıltılar durunca ya da savaş başlayınca hepsi eski haline döner.
  `/craftbuddy debug glows` dört ayarı da yazar.

## 0.2.7

- **Gathering glows:** the ore vein or herb in front is also found among the nameplates shown, by its own ID, when the
  game gives none for "the object in front". `/craftbuddy debug glows` now says how it was found and how many
  nameplates show.

**Türkçe**

- **Toplama ışıltıları:** oyun "öndeki nesne" için nameplate vermediğinde öndeki maden ya da bitki ekrandaki
  nameplate'ler arasında kendi kimliğiyle de aranır. `/craftbuddy debug glows` artık nasıl bulunduğunu ve ekranda kaç
  nameplate olduğunu söyler.

## 0.2.6

- **Opening in combat:** when the game would refuse it, CraftBuddy says so and opens when the fight ends (no more
  "action failed because of an AddOn").
- **World map dots** stay inside the map and follow its zoom smoothly (OpenMap).
- **Route card** grows with its longest step; a step's tooltip shows it in full.
- **Missing recipes:** the skill a vendor-seen recipe needs is shown; the game's own item tooltip (stats, Pawn and
  ForeverGear lines) shows under each row's tooltip; Fishing gets a "Next rank" tab (Expert book, Artisan quest).
  Recipe vendors are always remembered (no switch).
- **Gathering glows:** objects in front get a nameplate for the glow (as Lueur does).
- **Tracking reminder:** its tooltip shows, and the icon has a breathing gold glow.
- **Sound device:** switching devices restarts the sound again; leaving a party does not.
- **Mouse circle:** no opacity setting.

**Türkçe**

- **Savaşta açma:** oyun izin vermediğinde CraftBuddy bunu söyler ve savaş bitince açılır ("action failed because of
  an AddOn" hatası yok).
- **Dünya haritasındaki noktalar** haritanın içinde kalır ve zoom'u düzgün izler (OpenMap).
- **Rota kartı** en uzun adım kadar genişler; adımın ipucu onu tam gösterir.
- **Eksik tarifler:** satıcıda görülen tarifin istediği beceri görünür; her satırın ipucunun altında oyunun kendi eşya
  ipucu (statlar, Pawn ve ForeverGear satırları) çıkar; Balıkçılık'a "Sıradaki rütbe" sekmesi (Uzman kitabı, Usta
  görevi). Tarif satıcıları her zaman hatırlanır (ayar yok).
- **Toplama ışıltıları:** öndeki nesne ışık için nameplate alır (Lueur gibi).
- **Takip hatırlatıcısı:** ipucu görünür, ikonun etrafında nefes alan altın bir ışık var.
- **Ses cihazı:** cihaz değişince ses yine yeniden başlar; gruptan çıkınca başlamaz.
- **Fare halkası:** opaklık ayarı yok.

## 0.2.5

- **Mouse circle** (QoL, off by default): a ring around the mouse pointer, so you find it at a glance. Size, color
  (gold, your class's, white), opacity, and "Only in combat". It clears while you turn the camera with the mouse.

**Türkçe**

- **Fare halkası** (Kolaylıklar, varsayılan kapalı): fare imlecinin etrafında bir halka, imleci bir bakışta bulursun.
  Boyut, renk (altın, sınıfının rengi, beyaz), opaklık ve "Sadece savaşta". Kamerayı fareyle çevirirken görünmez olur.

## 0.2.4

- **Gathering glows** work on Forever: the game names the cursor over an ore vein or herb by a file ID, which
  CraftBuddy did not read, so nothing glowed. The vein, herb, quest object or chest in front now glows, bigger and
  brighter than before. `/craftbuddy debug glows` tells what the object in front is.
- **Tracking reminder:** a click on the Find Minerals or Find Herbs icon turns it on. The reminder hides as a fight
  starts and comes back after it.

**Türkçe**

- **Toplama ışıltıları** Forever'da çalışıyor: oyun maden ya da bitki üstündeki imleci bir dosya numarasıyla veriyor,
  CraftBuddy bunu okumuyordu, bu yüzden hiçbir şey parlamıyordu. Öndeki maden, bitki, görev nesnesi ya da sandık artık
  parlıyor, öncekinden büyük ve parlak. `/craftbuddy debug glows` öndeki nesnenin ne olduğunu söyler.
- **Takip hatırlatıcısı:** Find Minerals ya da Find Herbs ikonuna tıklayınca açılır. Hatırlatıcı savaş başlarken
  kaybolur, bitince geri gelir.

## 0.2.3

- **Enchanting:** one `Enchant · E` button instead of the count and "Enchant all" (one press is one enchant). Its key
  is set on the Enchanting page → Settings; it works only while the button shows, so E does what you bound to it
  everywhere else. An empty target slot is said in the chat.
- **Missing recipes** is now a tab on every crafting profession's page. First in the list: the book or quest that
  opens the next rank (Expert Cookbook, Under Wraps, the Artisan quests). The counts follow "Only what I can learn
  now". Remembering recipe vendors works now, keeps recipes CraftBuddy's data lacks, and says what it remembered.
- **Flight times** are in each flight point's tooltip on the flight map instead of a window beside it. The flight to
  take glows on top of the map.
- **Routes:** the dots on the world map sit above map addons' art (OpenMap); the waypoint arrow grows with a long
  step and its tooltip shows it in full.
- **Disenchant value** is left out for items the game will not disenchant (the enchanting wands, PvP rewards), and
  is one line in the bags.
- **Sound device:** leaving a party no longer restarts the sound; a switch is looked at again a moment later.
- Open with the profession window: a CraftBuddy window you closed and opened again stays open. Test window: the
  vendor reader prints every item.

**Türkçe**

- **Enchanting:** sayı seçici ve "Hepsini enchantla" yerine tek `Enchantla · E` düğmesi (bir basış bir enchant).
  Tuşu Enchanting sayfası → Ayarlar'dan seçilir; sadece düğme görünürken çalışır, başka her yerde E ona atadığın şeyi
  yapar. Hedef yuvası boşsa sohbete yazar.
- **Eksik tarifler** artık her üretim mesleğinin sayfasında bir sekme. Listenin başında sıradaki rütbeyi açan kitap
  ya da görev (Expert Cookbook, Under Wraps, Usta görevleri). Sayılar "Sadece şimdi öğrenebileceklerim"e uyar. Tarif
  satıcılarını hatırlama artık çalışıyor, CraftBuddy'nin verisinde olmayan tarifleri de saklıyor ve ne hatırladığını
  söylüyor.
- **Uçuş süreleri** yandaki pencere yerine uçuş haritasında her noktanın ipucunda. Uçulacak yer haritanın üstünde parlar.
- **Yol tarifi:** dünya haritasındaki noktalar harita addonlarının (OpenMap) çiziminin üstünde; yön oku uzun adımda
  genişler, ipucu adımı tam gösterir.
- **Disenchant değeri** oyunun bozmadığı eşyalarda (büyücülük asaları, PvP ödülleri) çıkmaz, çantada tek satırdır.
- **Ses cihazı:** gruptan çıkınca ses yeniden başlamaz; geçişe bir an sonra bir daha bakılır.
- Meslek penceresiyle aç: kapatıp tekrar açtığın CraftBuddy penceresi açık kalır. Test penceresi: satıcı okuyucu
  bütün eşyaları yazar.

## 0.2.2

- **Missing recipes:** a new page under the professions lists every recipe you can still learn, with where to get it:
  trainer, vendor, drop, object or quest (a dungeon's entrance for dungeon drops). The GPS button beside each one
  sets a waypoint with directions. Turn on "Remember recipe vendors" and the vendors you visit, including the
  Merchant's Favor ones, join the list with their price.
- **Navigation page:** waypoint, direction arrow, routes, the dots on the maps and flight times now have their own page
  in the sidebar (they were under Settings → Map and route).
- **Minimap button group:** addons that draw their own minimap button (not LibDBIcon) are grouped too, and "Choose"
  (or a right-click on the group button) lets you keep any button on the minimap.
- **Info bar:** dividers are clearly visible with a thickness setting; on a clear bar the text gets an outline so it
  stays readable (auto, on or off).
- **Best food at the vendor** now glows on the food and drink in the merchant window instead of a pop-up.
- **Reminders removed:** the Reminders page and the pop-up notifications are gone. The lure reminder lives on the
  Fishing page and shows in the warning line at the top of the screen.
- Long feature descriptions show on two lines and in full on hover.

**Türkçe**

- **Eksik tarifler:** mesleklerin altında yeni bir sayfa, öğrenebileceğin her tarifi nereden alınacağıyla listeler:
  eğitmen, satıcı, düşen, nesne ya da görev (zindanda düşenler için zindanın girişi). Yanındaki GPS düğmesi yol
  tarifiyle waypoint koyar. "Tarif satıcılarını hatırla" açıksa uğradığın satıcılar, Merchant's Favor ile satanlar
  dahil, fiyatlarıyla listeye girer.
- **Navigasyon sayfası:** waypoint, yön oku, yol tarifi, haritalardaki noktalar ve uçuş süreleri artık kenar çubuğunda
  kendi sayfasında (önceden Ayarlar → Harita ve yol).
- **Minimap butonlarını toplama:** kendi minimap butonunu çizen addonlar da (LibDBIcon olmayanlar) gruba girer;
  "Seç" (ya da grup butonuna sağ tık) ile istediğin butonu minimapte bırakabilirsin.
- **Bilgi çubuğu:** aradaki çizgiler net görünür ve kalınlığı ayarlanır; şeffaf çubukta yazılar kenarlıkla okunur kalır
  (otomatik, açık ya da kapalı).
- **Satıcıda en iyi yiyecek** artık bildirim yerine satıcı penceresinde yiyecek ve içeceği parlatır.
- **Hatırlatıcılar kaldırıldı:** Hatırlatıcılar sayfası ve bildirim kutuları yok. Yem hatırlatıcısı Balıkçılık
  sayfasında ve ekranın üstündeki uyarı satırında çıkar.
- Uzun özellik açıklamaları iki satır görünür, üstüne gelince tamamı.

## 0.2.1

- **Disenchant value on tooltips:** with "Material and recipe tooltips" on (Settings → Features), green, blue and
  purple weapons and armor show what disenchanting them brings on average, at the materials' cheapest price
  (Auctionator's, if you use it): "CraftBuddy · Disenchant: ≈ 18s".

**Türkçe**

- **Tooltip'te disenchant değeri:** "Malzeme ve tarif tooltip'leri" açıkken (Ayarlar → Özellikler) yeşil, mavi ve mor
  silah ve zırhlarda bozmanın ortalama ne getirdiği görünür, malzemelerin en ucuz fiyatıyla (Auctionator
  kullanıyorsan onunkiyle): "CraftBuddy · Disenchant: ≈ 18s".

## 0.2.0

The first release of CraftBuddy: everything from the 0.2.0 alphas below, in one file for everyone. Every feature
starts off; with everything off CraftBuddy does nothing. Found a problem? Leave a comment with a screenshot.

- **Professions:** a guide to 300 for every profession, shopping list, profit, craft queue, bulk enchant, the trade
  window panel, disenchanting, material and recipe tooltips; CraftBuddy can open with the profession window.
- **Gathering and fishing:** where to gather and fish, sessions with their worth, node memory, glows, catch alerts.
- **Directions:** step-by-step routes on foot, by flight, boat and zeppelin, dots on the minimap and the world map,
  the flight to take glowing on the flight map, flight paths to learn on the way, when the boat comes.
- **QoL:** auto-repair, junk selling, fast loot, the best food and quest reward, sound that follows your output
  device, and the Info Bar.

**Türkçe**

CraftBuddy'nin ilk sürümü: aşağıdaki 0.2.0 alfalarının hepsi, herkes için tek dosyada. Her özellik kapalı başlar;
hepsi kapalıyken CraftBuddy hiçbir şey yapmaz. Bir sorun mu buldun? Ekran görüntüsüyle yorum bırak.

- **Meslekler:** her meslek için 300'e rehber, alışveriş listesi, kâr, yapım kuyruğu, toplu enchant, meslek penceresi
  paneli, disenchant, malzeme ve tarif tooltip'leri; CraftBuddy meslek penceresiyle açılabilir.
- **Toplama ve balık:** nerede toplanır ve balık tutulur, değeriyle oturumlar, toplama noktası hafızası, ışıltılar,
  yakalama uyarıları.
- **Yol tarifi:** yürüyerek, uçuş, gemi ve zeplinle adım adım rota, minimapte ve büyük haritada noktalar, uçuş
  haritasında parlayan hedef, yoldaki uçuş noktalarını öğrenme, geminin ne zaman geldiği.
- **Kolaylıklar:** otomatik tamir, çöp satışı, hızlı yağma, en iyi yiyecek ve görev ödülü, ses çıkış cihazını izleme
  ve Bilgi çubuğu.

## 0.2.0-alpha.4

- **The flight to take glows on the flight map:** when your route says "Fly · Menethil Harbor", Menethil Harbor glows
  on the flight master's map.
- **Learn flight paths on the way** (Settings → Waypoint, on): a flight master you do not know yet, a short way off
  your walk, becomes a step of the route: "Learn the flight path: Sentinel Hill". Only unlearned ones, and only with
  "Flight points: Mine".
- **Sessions on the profession pages:** the Mining page starts a mining session, the Fishing page a fishing one; the
  "Kind" choice is gone there, and the fishing-only switches show only on the Fishing page.
- Fixed: the route's dots did not show on OpenMap's seamless map; Shift + right-click on a map icon zoomed the map
  out instead of giving directions.
- Every route over the travel data is now checked offline, for both factions, from every place to every place.

**Türkçe**

- **Uçulacak yer uçuş haritasında parlar:** rota "Uç · Menethil Harbor" diyorsa uçuş ustasının haritasında Menethil
  Harbor parlar.
- **Yoldaki uçuş noktalarını öğren** (Ayarlar → Waypoint, açık): yürüdüğün yoldan az sapan, henüz bilmediğin bir uçuş
  ustası rotada bir adım olur: "Uçuş yolunu öğren: Sentinel Hill". Sadece öğrenilmemişler ve sadece "Uçuş noktaları:
  Bildiklerim" seçiliyken.
- **Meslek sayfalarında oturum:** Madencilik sayfası madencilik, Balıkçılık sayfası balıkçılık oturumu başlatır;
  oradaki "Tür" seçimi kalktı, sadece balığa özel anahtarlar sadece Balıkçılık sayfasında.
- Düzeltildi: rotanın noktaları OpenMap'in dikişsiz haritasında görünmüyordu; haritada bir simgeye Shift + sağ tık
  yol tarifi yerine haritayı uzaklaştırıyordu.
- Seyahat verisindeki her rota artık iki fraksiyon için her yerden her yere çevrimdışı denetleniyor.

## 0.2.0-alpha.3

- **Bulk enchant** (Enchanting, in the guide beside the profession window): a count with arrows (Shift: by 10),
  "Enchant all (n)" for what your reagents allow, and an "Enchant · 7 left" button. Each press enchants the item in
  the window's target slot once and answers "replace the enchant?" without a popup; the game lets only your own press
  answer it, so it is one enchant per press. Bind a key to it under Key Bindings → CraftBuddy. When it cannot enchant,
  it says why in the chat.
- **Open with the profession window** (Settings → Features, off by default): CraftBuddy opens on that profession's
  page and closes with the window, unless you had it open already.
- **Dotted route on the maps** (Settings → Waypoint, on): dots along every step to your destination on the minimap
  and the world map, one colour per walk, flight and boat.
- **When the boat comes:** after one ride CraftBuddy knows a boat's or zeppelin's timetable; at the dock the Nav Pill
  says "Boat in ~30 s", before that "one every ~3 min".
- **Sound follows your output device** (QoL → Game, off by default): switch speakers or headset and the game's sound
  switches with them (the game's output must be System Default).
- **Lines between Info Bar items** (Info Bar page, off by default).
- The Conveniences page is called **QoL** in English.
- Fixed: the arrow and some symbols drew as boxes (skill ranges now read "47-300", paths "Settings > Features"); the
  guide's craft button ran past the window; a guide row click did not show the recipe on Tailoring, First Aid or
  Cooking; waiting near a pier filled the route card with the same walk again and again.

**Türkçe**

- **Toplu enchant** (Enchanting, meslek penceresinin yanındaki rehberde): oklu sayı seçici (Shift: 10'ar), malzemenin
  yettiği kadar "Hepsini enchantla (n)" ve "Enchantla · 7 kaldı" düğmesi. Her basış, pencerenin hedef yuvasındaki eşyayı
  bir kez enchantlar ve "eski enchantın yerine geçsin mi?" sorusunu pencere açmadan cevaplar; oyun bunu sadece senin
  basışına izin verdiği için her basış bir enchant. Tuş atamak için: Tuş Atamaları → CraftBuddy. Enchantlayamazsa
  nedenini sohbete yazar.
- **Meslek penceresiyle aç** (Ayarlar → Özellikler, varsayılan kapalı): CraftBuddy o mesleğin sayfasında açılır ve
  pencereyle kapanır; sen zaten açtıysan açık kalır.
- **Haritalarda noktalı yol** (Ayarlar → Waypoint, açık): minimapte ve büyük haritada hedefe giden her adım boyunca
  noktalar; yürüme, uçuş ve gemi için ayrı renk.
- **Gemi ne zaman gelir:** bir yolculuktan sonra CraftBuddy gemi ya da zeplinin tarifesini bilir; iskelede Nav Pill
  "Gemi ~30 sn sonra" der, öncesinde "sefer aralığı ~3 dk".
- **Ses çıkış cihazını izlesin** (Kolaylıklar → Oyun, varsayılan kapalı): hoparlör ya da kulaklığı değiştirince oyunun
  sesi de onlarla değişir (oyunun çıkışı Sistem Varsayılanı olmalı).
- **Bilgi çubuğunda bilgiler arasında çizgi** (Bilgi çubuğu sayfası, varsayılan kapalı).
- İngilizce arayüzde Kolaylıklar sayfasının adı artık **QoL**.
- Düzeltildi: ok ve bazı simgeler kutu olarak çiziliyordu (beceri aralıkları artık "47-300", yollar
  "Ayarlar > Özellikler"); rehberdeki yapım düğmesi pencereden taşıyordu; Terzilik, İlk Yardım ve Aşçılıkta rehber
  satırına tıklamak tarifi göstermiyordu; iskele yakınında beklerken rota kartı aynı yürüyüşle doluyordu.

## 0.2.0-alpha.2

- **Best quest reward** (Conveniences, off by default): the biggest upgrade among a quest's rewards glows; with no
  upgrade, a gold coin marks the one that sells for most. Pick who decides what is an upgrade: Automatic, Pawn or
  ForeverGear. Pawn tells how big an upgrade is; ForeverGear only yes or no, so several of its upgrades all glow.

**Türkçe**

- **En iyi görev ödülü** (Kolaylıklar, varsayılan kapalı): görev ödülleri arasında en büyük yükseltme parlar;
  yükseltme yoksa en pahalıya satılanın üstüne altın simgesi gelir. Neyin yükseltme olduğuna kimin karar vereceğini
  seç: Otomatik, Pawn ya da ForeverGear. Pawn ne kadar büyük olduğunu söyler; ForeverGear sadece evet ya da hayır,
  bu yüzden onun birden çok yükseltmesi birlikte parlar.

## 0.2.0-alpha.1

First public alpha of CraftBuddy, a profession addon for World of Warcraft: Forever (it grew out of Nestie). Every
feature starts off; with everything off CraftBuddy does nothing.

- **New window:** your professions in the sidebar with their skill, a page per profession, Settings → Features with
  every switch, "What do you do?" at the first start.
- **Crafting:** a guide to 300 with recommended recipes, a shopping list (bags, bank, alts; send to Auctionator),
  profit, a craft queue, the trade window panel (cheapest skill-ups, next queued craft, Enchant and confirm),
  disenchanting (tab and Alt + click), material and recipe tooltips.
- **Gathering and fishing:** where to gather and where to level Fishing at your skill, gold per hour by place, node
  memory with a route on the minimap, glows, catch alerts, a fishing outfit, Lockpicking and Camping pages.
- **More:** Characters page with cooldowns, cooldown and rank cap reminders, "Search or go" to towns, profession and
  cooldown on the Info Bar, gold with two decimals, local or realm clock, and grouping addon buttons on the minimap.

**Türkçe**

CraftBuddy'nin ilk açık alfa sürümü: World of Warcraft: Forever için bir meslek addonu (Nestie'den doğdu). Her özellik
kapalı başlar; hepsi kapalıyken CraftBuddy hiçbir şey yapmaz.

- **Yeni pencere:** kenar çubuğunda becerileriyle meslekler, her mesleğe bir sayfa, bütün anahtarlarıyla Ayarlar →
  Özellikler, ilk açılışta "Neyle uğraşıyorsun?".
- **Zanaat:** önerilen tariflerle 300'e rehber, alışveriş listesi (çanta, banka, alt'lar; Auctionator'a gönder), kâr,
  yapım kuyruğu, meslek penceresi paneli (en ucuz puanlar, kuyruktaki sıradaki, Enchant bas ve onayla), disenchant
  (sekme ve Alt + tık), malzeme ve tarif tooltip'leri.
- **Toplama ve balık:** becerine göre nerede toplanır ve balık nerede kasılır, yer başına saatlik kazanç, minimapte
  rotalı toplama noktası hafızası, ışıltılar, yakalama uyarıları, balık takımı, Kilit Açma ve Kamp sayfaları.
- **Dahası:** bekleme süreleriyle Karakterler sayfası, bekleme süresi ve rütbe sınırı hatırlatıcıları, şehirlere
  "Ara veya git", bilgi çubuğunda meslek ve bekleme süresi, iki ondalıklı altın, yerel ya da sunucu saati ve
  minimapteki addon butonlarını toplama.

## 0.1.0-test.1

First test build of CraftBuddy, a profession addon for World of Warcraft: Forever. It starts from Nestie 3.7.1's
profession, fishing, route and convenience features. Not released yet: installed by hand for testing.

- **Kept from Nestie:** one-key fishing with the lure on the key, the sound enhancer, gathering sessions and their
  history, where to fish, the skill-up guide beside the profession window, the skinnable corpse mark, waypoints, the
  Nav Pill and step-by-step routes, auto-repair, junk selling, fast loot, the best food at vendors and the Info Bar.
- **New:** the gathering tracking reminder lives in Professions (Find Herbs, Find Minerals). The first start asks
  for the language with English chosen. Settings → Experimental holds switches for in-game tests.
- **Gone:** quests, the threat meter, combat text, the interface bars, the gear advisor and the missing buff reminder.

**Türkçe**

CraftBuddy'nin ilk test sürümü: World of Warcraft: Forever için bir meslek addonu. Nestie 3.7.1'in meslek, balık,
yol tarifi ve kolaylık özelliklerinden başlar. Henüz yayınlanmadı: test için elle kurulur.

- **Nestie'den kalanlar:** yemi de takan tek tuşla balık, ses güçlendirici, toplama oturumu ve geçmişi, nerede balık
  tutulur, meslek penceresinin yanındaki beceri rehberi, deri yüzülebilir ceset işareti, waypoint, Nav Pill ve adım
  adım yol tarifi, otomatik tamir, çöp satışı, hızlı yağma, satıcıda en iyi yiyecek ve bilgi çubuğu.
- **Yeni:** takip hatırlatıcısı (Find Herbs, Find Minerals) artık Meslekler'de. İlk açılışta dil sorulur, English
  seçili gelir. Ayarlar → Deneysel, oyunda denenecek anahtarları tutar.
- **Çıkanlar:** görevler, tehdit sayacı, savaş yazısı, arayüz çubukları, ekipman danışmanı ve eksik buff hatırlatıcısı.
