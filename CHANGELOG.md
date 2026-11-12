# Nestie

## 3.7.1

### Fixes

- **One-key fishing no longer deletes your skill's key binding:** setting the fishing key used to replace whatever was on that key in your key bindings, such as a skill on your action bar. Nestie now keeps the key in its own settings and never changes your key bindings.
- **The key fishes only while a fishing pole is in your main hand:** with the pole it casts and hooks; with a weapon in your hand, or in combat, it does what you bound to it. One key can now be both your skill and your fishing key.
- **If an older Nestie already took a key:** Nestie keeps fishing on it and says so once in the chat. Bind your skill to that key again in Key Bindings and the key does both. Nestie cannot put the old binding back by itself, because it never saved it.

**Türkçe**

### Düzeltmeler

- **Tek tuşla balık artık yeteneğinin tuş atamasını silmiyor:** balık tuşunu atamak, o tuşta tuş atamalarında ne varsa (ör. aksiyon çubuğundaki bir yetenek) onun yerine geçiyordu. Nestie artık tuşu kendi ayarında tutuyor ve tuş atamalarını hiç değiştirmiyor.
- **Tuş sadece ana elinde olta varken balık tutar:** olta eldeyken olta atar ve çeker; elinde silah varken ya da savaşta, ona ne atadıysan onu yapar. Bir tuş artık hem yeteneğin hem balık tuşun olabilir.
- **Nestie'nin eski bir sürümü bir tuşu zaten aldıysa:** Nestie o tuşta balık tutmaya devam eder ve sohbette bir kez söyler. Yeteneğini Key Bindings'ten o tuşa yeniden ata, tuş ikisini de yapar. Nestie eski atamayı hiç kaydetmediği için kendisi geri koyamaz.

## 3.7.0

### Professions

- **Click a recipe in the cheapest skill-ups window to find it in the profession window:** the list on the left selects that recipe and scrolls to it. This works for the cheapest skill-ups, the route steps and the Upgrades tab. Dragging the window from a row still only moves it.

**Türkçe**

### Meslekler

- **En ucuz beceri penceresinde bir tarife tıkla, meslek penceresinde bul:** soldaki liste o tarifi seçer ve oraya kayar. En ucuz becerilerde, yol adımlarında ve Yükseltmeler sekmesinde çalışır. Pencereyi bir satırdan sürüklemek yine sadece taşır.

## 3.6.0

### Professions

- **A fishing session ends when you take up a weapon:** put a weapon (anything but a fishing pole) in your main hand and the fishing session stops and goes to the history. Taking the pole off with nothing in its place, the off hand, and mining, herbalism or skinning sessions are left alone.
- **The session window shows the result for a minute:** its title says the session ended and the clock stands still. It closes by itself after a minute, or at once with ×. A new session takes its place right away.
- **Stop when a weapon goes on** on the Gathering session card switches this off.

**Türkçe**

### Meslekler

- **Eline silah alınca balıkçılık oturumu biter:** ana eline bir silah (olta dışında herhangi biri) takınca balıkçılık oturumu durur ve geçmişe yazılır. Oltayı çıkarıp elini boş bırakmak, yan el ve madencilik, bitki toplama ya da deri yüzme oturumları etkilenmez.
- **Oturum penceresi sonucu bir dakika gösterir:** başlık oturumun bittiğini söyler, süre durur. Bir dakika sonra kendiliğinden, × ile hemen kapanır. Yeni bir oturum başlarsa pencere hemen onu gösterir.
- Toplama oturumu kartındaki **Silah alınca bitir** bunu kapatır.

## 3.5.0

### Professions

- **Tabs on the cheapest skill-ups window:** All, then orange, yellow and green, each with how many of your recipes have that colour. Pick one to see only that colour's cheapest skill-ups. The window remembers the tab.
- **Upgrades tab:** what your profession makes that is better than your gear: the recipes you know, and the ones a trainer teaches you at your skill now, with the cost of a craft or of learning it. On every tab, a small green arrow marks a recipe whose item is an upgrade.
- **Pick whose word counts:** Professions → Skill-up guide → **Upgrades from**: Automatic (ForeverGear, then Pawn, then Nestie's Gear module), or one of them. Pawn and ForeverGear can be switched off in Settings → Compatibility. Pawn's own bag arrows stay as they are.

**Türkçe**

### Meslekler

- **En ucuz beceri penceresinde sekmeler:** Tümü, sonra turuncu, sarı ve yeşil; her birinin yanında o renkte kaç tarifin olduğu. Birini seç, sadece o rengin en ucuz becerileri görünsün. Pencere seçtiğin sekmeyi hatırlar.
- **Yükseltmeler sekmesi:** mesleğinle yapılan, ekipmanından daha iyi eşyalar: bildiğin tarifler ve eğitmenin şu anki becerinle öğrettikleri, bir yapımın ya da öğrenmenin fiyatıyla. Her sekmede, eşyası yükseltme olan tarifin ikonunda küçük yeşil bir ok.
- **Kimin sözü geçsin, sen seç:** Meslekler → Beceri rehberi → **Yükseltmelerin kaynağı**: Otomatik (ForeverGear, sonra Pawn, sonra Nestie'nin Ekipman modülü) ya da biri. Pawn ve ForeverGear Ayarlar → Uyumluluk'tan kapatılabilir. Pawn'ın kendi çanta okları olduğu gibi kalır.

## 3.4.3

### Fixes

- **The cheapest skill-ups window works again, for real this time:** Nestie listened for a profession event the Forever client no longer has. Its event handling then failed while cleaning up, and Nestie turned the window's open and close handling off after the first try. That is why the window did not close with the profession window, did not come back after ×, and in the end did not open at all. Nestie's event handling now copes with events the client does not know. This fix is in Nestie's core, so it covers every feature, not only the window.
- The Professions settings, which the same error could switch off until `/reload`, keep working.

**Türkçe**

### Düzeltmeler

- **En ucuz beceri penceresi yine çalışıyor, bu sefer gerçekten:** Nestie, Forever istemcisinde artık olmayan bir meslek olayını dinliyordu. Olay sistemi bunu temizlerken hata verdi ve Nestie pencerenin açılış ve kapanış işini ilk denemeden sonra kapattı. Pencerenin meslek penceresiyle kapanmaması, × sonrası geri gelmemesi ve sonunda hiç açılmaması bundandı. Nestie'nin olay sistemi artık istemcinin bilmediği olaylarla baş edebiliyor. Düzeltme Nestie'nin çekirdeğinde, bu yüzden sadece bu pencereyi değil her özelliği kapsıyor.
- Aynı hatanın `/reload`'a kadar kapatabildiği Meslekler ayarları artık çalışmaya devam ediyor.

## 3.4.2

### Professions

- **The cheapest skill-ups window opens again:** 3.4.1 hid it while the professions overview page was in front. For some players that page stays in front while a profession is open, so the window never showed. It now shows whenever a profession is open, wherever the profession window is.
- `/nestie debug guide` tells what the window sees, for when it still does not show.

**Türkçe**

### Meslekler

- **En ucuz beceri penceresi yine açılıyor:** 3.4.1 onu mesleklerin genel bakış sayfası öndeyken gizliyordu. Bazı oyuncularda o sayfa meslek açıkken de önde kaldığı için pencere hiç görünmüyordu. Artık bir meslek açık olduğu sürece görünüyor.
- `/nestie debug guide`, pencerenin ne gördüğünü yazar; yine de açılmazsa işe yarar.

## 3.4.1

### Professions

- **Move the cheapest skill-ups window:** drag it from anywhere on it; it opens where you left it from then on. **Reset position** on the Skill-up guide card puts it back beside the profession window.
- **It comes back after ×:** closing it with × now hides it only until you open the profession window again or switch to another profession. Before, reopening the window did not always bring it back.
- **It no longer sits on the profession tabs:** it opens past the tabs on the right side of the profession window, so every tab stays clickable. While the professions overview is in front, it hides.

**Türkçe**

### Meslekler

- **En ucuz beceri penceresini taşı:** herhangi bir yerinden tutup sürükle; bundan sonra bıraktığın yerde açılır. Beceri rehberi kartındaki **Yeri sıfırla** onu meslek penceresinin yanına geri koyar.
- **× sonrası geri geliyor:** × ile kapatınca artık sadece meslek penceresini yeniden açana ya da başka bir mesleğe geçene kadar gizleniyor. Önceden pencereyi yeniden açmak onu her zaman geri getirmiyordu.
- **Meslek sekmelerinin üstünde durmuyor:** meslek penceresinin sağındaki sekmelerin ötesinde açılıyor, her sekme tıklanabilir kalıyor. Mesleklerin genel bakışı öndeyken gizleniyor.

## 3.4.0

### Professions

- **The fishing key puts the lure on:** turn on **Put on a lure first** in Professions → One-key fishing. When your pole has no lure and one is in your bags, the fishing key puts the strongest lure you can use on the pole; press again to cast. When the lure wears off, the key puts the next one on. A lure that will not go on (your skill is too low, say) is passed over after two tries, so the key never stops fishing. Off by default.
- **Mouse buttons for one-key fishing:** **Set key** now takes the middle and side mouse buttons too (with Shift, Ctrl or Alt if you hold them). A left or right click cancels.
- **Cheapest skill-ups window:** it now closes with the profession window, has a close button (×), and the tabs of a window opened beside it no longer cover it. The route title shows the coin icon instead of its raw code.

**Türkçe**

### Meslekler

- **Yemi balık tuşu takıyor:** Meslekler → Tek tuşla balık'ta **Önce yemi tak**'ı aç. Oltanda yem yokken çantanda yem varsa balık tuşu, kullanabildiğin en güçlü yemi oltaya takar; atmak için tekrar bas. Yemin süresi bitince tuş sıradakini takar. Takılamayan bir yem (ör. becerin yetmiyor) iki denemeden sonra atlanır, böylece tuş balık tutmayı hiç bırakmaz. Varsayılan kapalı.
- **Tek tuşla balıkta fare tuşları:** **Tuş ata** artık farenin orta ve yan tuşlarını da alıyor (basılı tutarsan Shift, Ctrl veya Alt ile). Sol ya da sağ tık vazgeçer.
- **En ucuz beceri penceresi:** artık meslek penceresiyle birlikte kapanıyor, bir kapatma düğmesi (×) var ve yanında açılan pencerenin sekmeleri üstüne çıkmıyor. Yol başlığında para ikonunun ham kodu yerine ikonun kendisi görünüyor.

## 3.3.0

### Professions

- **Several skinnable corpses glow at once:** the corpse nameplate option now stays on while the skinning mark runs (out of combat), so every corpse the game leaves a nameplate on lights up, not only the one in front of you. While it is on, an NPC or object in front of you may show the game's nameplate too. It still turns off for fights, and the card tells you if you switched the option off yourself.

### Routes

- **Flight times at the flight master:** beside the flight map, a small window lists where you can fly from here and about how long each flight takes, the fastest first. Flights with stops say so, and the tooltip shows each stop, each leg's time and the cost. Times you have flown before show to the second; the rest are estimates (~). Off by default: Settings → Waypoint → **Flight times at the flight master**.

**Türkçe**

### Meslekler

- **Birden çok deri yüzülebilir ceset aynı anda parlıyor:** işaret çalışırken (savaş dışında) ceset nameplate ayarı artık sürekli açık; oyunun nameplate'ini açık bıraktığı her ceset parlar, sadece önündeki değil. Açıkken önündeki bir NPC ya da nesnede de oyunun nameplate'i görünebilir. Savaşta yine kapanır; ayarı kendin kapattıysan kart söyler.

### Yol tarifi

- **Uçuş ustasında süreler:** uçuş haritasının yanında küçük bir pencere, buradan nereye uçabildiğini ve her uçuşun yaklaşık süresini en kısası önce gösterir. Aktarmalı uçuşlar belirtilir; tooltip'te duraklar, her bacağın süresi ve ücret. Daha önce uçtuğun uçuşlar saniyesine kadar, diğerleri tahmini (~). Varsayılan kapalı: Ayarlar → Waypoint → **Uçuş ustasında süreler**.

## 3.2.0

### Professions

- **Skinnable corpses glow:** walk up to a corpse you can skin and it lights up, with a small hide over it and a few sparks. A corpse your skill is too low for gets a still, grey hide instead (you can turn that off). Only for characters who know Skinning, after the loot is taken and out of combat. Off by default: Professions → Gathering → **Skinnable corpses**.
- It uses the game's interact targeting, like Forever Loot Sparkles does for loot: the corpse in front of you gets the game's nameplate (its name and an empty bar), and the mark hangs under it. While it is on, the game's **Enable Interact Key** targeting stays on; turning the card off puts your settings back.
- One-key fishing and the skinning mark can now hold the same game option together; it goes back once both are done.
- `/nestie debug skinning` says what the game tells Nestie about the corpse in front of you.

**Türkçe**

### Meslekler

- **Deri yüzülebilir cesetler parlıyor:** derisini yüzebileceğin bir cesede yaklaş; üstünde küçük bir post ve birkaç kıvılcımla parlar. Becerinin yetmediği bir cesette onun yerine soluk, hareketsiz gri bir post durur (kapatılabilir). Sadece Deri Yüzme bilen karakterlerde, ganimet alındıktan sonra ve savaş dışında. Varsayılan kapalı: Meslekler → Toplama → **Deri yüzülebilir cesetler**.
- Oyunun etkileşim hedeflemesini kullanır (Forever Loot Sparkles'ın ganimet için yaptığı gibi): önündeki cesede oyunun nameplate'i (adı ve boş bir çubuk) açılır, işaret onun altına asılır. Açıkken oyunun **Enable Interact Key** hedeflemesi açık kalır; kartı kapatınca ayarların geri gelir.
- Tek tuşla balık ve deri işareti artık aynı oyun ayarını birlikte tutabiliyor; ikisi de bitince ayar geri döner.
- `/nestie debug skinning` oyunun önündeki ceset hakkında Nestie'ye ne söylediğini yazar.

## 3.1.1

- **Directions on OpenMap's seamless map:** Shift + right-click on the world map works again while OpenMap shows it seamless: the waypoint goes to the zone under the cursor, as in 2.x. It can be turned off in Settings → Compatibility → OpenMap.

**Türkçe**

- **OpenMap'in dikişsiz haritasında yol tarifi:** OpenMap haritayı dikişsiz gösterirken dünya haritasında Shift + sağ tık yine çalışıyor: waypoint, 2.x'teki gibi imlecin altındaki bölgeye kurulur. Ayarlar → Uyumluluk → OpenMap'ten kapatılabilir.

## 3.1.0

### Gear

- **Upgrade icons in Baganator:** Baganator draws its own bags, so Nestie's arrow never showed there. Nestie is now Baganator's upgrade source: Baganator puts its own upgrade icon on what Nestie calls an upgrade. If Baganator already uses another source (Pawn), pick Nestie in Baganator's settings; Settings → Compatibility tells you which one is in use.

### Buffs

- **Buffs cast in combat, for real this time:** a buff you cast in combat (Lightning Shield, an armor) now leaves the reminder at once however the game hides your auras in combat. Shaman weapon imbues cast in combat go too.
- `/nestie debug buffs` and debug mode (`/nestie debug on`) now say what the game shows in combat. If an icon still stays, please send us those lines.

### Quests

- A dead mob no longer keeps its quest mark and count when its corpse's nameplate stays up.

### Removed

- **Mailbox "Take all":** the game's inbox has its own Open All button, and mail addons do this better. Its setting is cleaned up at login.

**Türkçe**

### Ekipman

- **Baganator'da yükseltme ikonu:** Baganator çantayı kendisi çizdiği için Nestie'nin oku orada hiç görünmüyordu. Nestie artık Baganator'ın yükseltme kaynağı: Baganator, Nestie'nin yükseltme dediği eşyalara kendi ikonunu koyar. Baganator başka bir kaynak (Pawn) kullanıyorsa Baganator ayarlarından Nestie'yi seç; hangisinin kullanıldığını Ayarlar → Uyumluluk söyler.

### Bufflar

- **Savaşta atılan bufflar, bu sefer gerçekten:** savaşta attığın buff (Lightning Shield, bir zırh) oyun savaşta auraları nasıl gizlerse gizlesin hatırlatıcıdan hemen düşer. Shaman'ın savaşta attığı silah büyüleri de düşer.
- `/nestie debug buffs` ve debug modu (`/nestie debug on`) artık oyunun savaşta ne gösterdiğini yazar. Bir ikon hâlâ kalıyorsa bu satırları bize gönder.

### Görevler

- Ölü bir yaratığın cesedinin nameplate'i açık kalınca görev işareti ve sayısı artık üstünde kalmıyor.

### Kaldırılanlar

- **Posta kutusunda Hepsini al:** oyunun gelen kutusunda kendi Open All düğmesi var, posta addonları da bu işi daha iyi yapıyor. Ayarı girişte temizlenir.

## 3.0.0

Nestie gets lighter. Features that other addons already do better are gone, so Nestie loads less, uses less memory and stays out of your way.

### Removed (use these instead)

- **Auction house** (Nestie's window, scans, price book, tooltip prices, crafting profit): use **Auctionator**. The gathering session and the skill-up guide still value items with Auctionator's prices when it is installed.
- **Training list** and the **Training** button under the spellbook: use **What's Training?**.
- **Seamless world map**, map layers, map search, marks and the pen: use **OpenMap**. Shift + right-click on the world map still gives directions (on OpenMap's flat view).
- **Dungeon Journal**: use the game's own Dungeon Journal.
- **Services** and **Weapon Trainers** pages, the nearest-NPC entries in the minimap tracking menu, NPC pins on the minimap and the world map, learning mode and `/nestie export`: use **Questie** to find trainers, vendors and other NPCs. With them go Overview's nearby tiles and suggestions, the search's nearest results, and the class trainer, profession rank, low durability and full bags notes.
- Nestie no longer adds anything to Blizzard's menus. Right-click the minimap button (or the LibDBIcon, LibDataBroker or Addon Compartment launcher) for Nestie's own **quick menu**: open Nestie, your automation switches and layout mode; `/nestie menu` opens it too.
- The saved data of the removed features is cleaned up at the first login; every other setting stays as it was.

### Buffs

- **Tracking abilities:** the missing buff reminder now also shows Find Herbs, Find Minerals and Find Treasure while you know one and none is on, each with its own switch (Reminders → Buffs → Tracking abilities). Your class's tracking (Track Beasts, Sense Undead, …) is there too, off until you turn it on.
- **Buffs cast in combat:** with "Show in combat" on, a buff you cast in combat (Lightning Shield, an armor, a weapon oil…) leaves the reminder at once instead of when the fight ends.

**Türkçe**

Nestie hafifliyor. Başka addonların zaten daha iyi yaptığı özellikler kaldırıldı; Nestie daha az yüklenir, daha az bellek kullanır ve yolundan çekilir.

### Kaldırılanlar (yerine bunları kullan)

- **Müzayede** (Nestie'nin penceresi, taramalar, fiyat defteri, tooltip fiyatları, üretim kârı): **Auctionator** kullan. Toplama oturumu ve beceri rehberi, Auctionator kuruluysa eşyaları onun fiyatıyla değerlendirmeye devam eder.
- **Eğitim listesi** ve büyü kitabının altındaki **Eğitim** düğmesi: **What's Training?** kullan.
- **Dikişsiz dünya haritası**, harita katmanları, harita araması, işaretler ve kalem: **OpenMap** kullan. Dünya haritasında Shift + sağ tık yol tarifi vermeye devam eder (OpenMap'in düz görünümünde).
- **Zindan Rehberi**: oyunun kendi Dungeon Journal'ını kullan.
- **Hizmetler** ve **Silah Eğitmenleri** sayfaları, minimap dürbün menüsündeki en yakın NPC öğeleri, minimap ve dünya haritasındaki NPC pin'leri, öğrenme modu ve `/nestie export`: eğitmen, satıcı ve diğer NPC'leri bulmak için **Questie** kullan. Onlarla birlikte Genel bakış'ın yakındakiler ve öneriler bölümleri, aramanın en yakın sonuçları ve sınıf eğitmeni, meslek rütbesi, düşük dayanıklılık ve dolu çanta bildirimleri de kalktı.
- Nestie artık Blizzard'ın menülerine hiçbir şey eklemez. Minimap butonuna (ya da LibDBIcon, LibDataBroker veya Addon Compartment başlatıcısına) sağ tıkla: Nestie'nin kendi **hızlı menüsü** açılır; Nestie'yi aç, otomasyon anahtarların ve yerleşim modu. `/nestie menu` de açar.
- Kaldırılan özelliklerin kayıtlı verisi ilk girişte temizlenir; diğer bütün ayarların olduğu gibi kalır.

### Bufflar

- **Takip yetenekleri:** eksik buff hatırlatıcısı artık Find Herbs, Find Minerals ve Find Treasure'ı da gösterir: birini biliyorsan ve hiçbiri açık değilse; her birinin kendi anahtarı var (Hatırlatıcılar → Bufflar → Takip yetenekleri). Sınıfının takipleri (Track Beasts, Sense Undead, …) de orada, sen açana kadar kapalı.
- **Savaşta atılan bufflar:** "Savaşta da göster" açıkken savaşta attığın buff (Lightning Shield, bir zırh, bir silah yağı…) savaş bitince değil, hemen hatırlatıcıdan düşer.

## 2.4.1

- **Damage numbers:** picking a font no longer shows "Something went wrong (settings:row)", and the preview no longer goes away until you /reload: it changes with the font you pick.

**Türkçe**

- **Hasar sayıları:** font seçmek artık "Bir şeyler ters gitti (settings:row)" hatası vermiyor; önizleme de /reload yapana kadar kaybolmuyor, seçtiğin fontla değişiyor.

## 2.4.0

### Training (new)

- **What can I train?** Nestie → Training (Character), and the **Training** button under the spellbook: every spell your class trainer teaches that you do not know yet, in **Available now**, **Needs something first**, **Coming soon** (the next two levels) and **Later levels**, with the cost of each and the total of what you can train now.
- Hover a spell for the game's own tooltip with its cost and level; **right-click** puts it aside (Ignored, per character), **Shift + click** links it in chat. A search box, the nearest class trainer with directions, and a count in the sidebar.
- Racial spells, your faction's teleports, talent ranks (only once you have the talent) and poison skill are taken into account.
- The data comes from What's Training?'s Forever lists (MIT License; credited in the addon and the README) and follows it: the weekly data refresh checks it too.

**Türkçe**

### Eğitim (yeni)

- **Eğitmende ne var?** Nestie → Eğitim (Karakter) ve büyü kitabının altındaki **Eğitim** düğmesi: sınıf eğitmeninin öğrettiği, henüz bilmediğin her büyü; **Şimdi öğrenilebilir**, **Önce başka bir büyü gerekiyor**, **Yakında** (sonraki iki seviye) ve **Sonraki seviyeler** bölümlerinde, her birinin ücreti ve şimdi öğrenebileceklerinin toplamıyla.
- Bir büyünün üstüne gel: oyunun kendi tooltip'i, ücreti ve seviyesi; **sağ tık** onu bir kenara koyar (Yok sayılanlar, karakter başına), **Shift + tık** sohbete bağlantısını koyar. Arama, en yakın sınıf eğitmenine yol tarifi ve kenar çubuğunda sayı.
- Irk büyüleri, tarafının teleportları, yetenek rütbeleri (yetenek alınınca) ve zehir becerisi hesaba katılır.
- Veri What's Training?'in Forever listelerinden (MIT lisansı; addonda ve README'de atıf) ve onu izler: haftalık veri tazelemesi onu da kontrol eder.

## 2.3.0

Map layers, a skill-up route for professions, and the "later" list of the dungeon journal and the auction house. Written from the client's and CMaNGOS's data; not tested in the game yet: please report anything that looks wrong with a screenshot.

### Map (new)

- **Map layers:** Nestie → Map → **Map layers**, and the world map's own filter menu (top right) under **Nestie**. Each layer is off until you turn it on, and works on the game's map with or without the seamless map.
- **Dungeon entrances:** every dungeon and raid entrance, colored by your level (the journal's colors), raids with a skull; Blackrock Mountain and Ahn'Qiraj as one pin each. Click: the Dungeon Journal on that dungeon; right-click: directions.
- More layers: **flight masters** (known ones in color; a click gives directions), **boats** and **zeppelins and airships** (a click on a dock goes to the other end), your **group** in class colors, **quest points** in the zones next door on the seamless map, **town services** on zone maps.
- **Map tools** (Nestie → Map, off until you turn them on): search zones, dungeons, flight masters and NPCs from the map; find me; **map marks** with a note and a color (Ctrl + click, share with the group, guild or target, or as a code); a **pen** (draw, line, arrow, circle, raid marks, six inks); a label with the zone, its levels, fishing skill and coordinates.
- **Ground detail up close** (Nestie → Map → Seamless world map, off until you turn it on): at the deepest zooms the minimap's own pictures of the ground take over from the painted map, also where the game has no map.
- **Curved routes:** boats, zeppelins and airships follow the way they really go, and a new **Flight paths** layer draws the flights between your flight masters (in color where you know both ends).
- Unexplored areas shown, dimmed or hidden; a flat sea between zones; the size of Nestie's pins, a fade while moving, from which maps they show; the windowed map's size. Flight times are learned from your own flights.
- World map pins keep their size at every zoom, and right-click opens their menu.

### Professions

- **Route to the cap:** under the skill-up guide, the whole way from your skill to your rank's cap: which recipe from which skill, how many crafts, what it costs, which trainer recipes to learn on the way.

### Services

- New categories, hidden until you turn them on: **riding trainer** (dimmed below level 40), **spirit healer**, **rare creature** (with its level).

### Dungeon Journal

- **Favorites:** a star on every card and dungeon page; favorites open the grid.
- **Recipes tab:** the recipes a dungeon drops, by profession, with the skill they need and whether you know them.
- **Boss pins** on the Map tab where the boss's floor is known.
- **Dungeon entrance for your level** in the minimap tracking menu.

### Auction house

- **My auctions:** pick several (or every undercut one) and cancel them, a click each after one confirmation.
- **Shopping lists:** search several items at once with `;` (linen; wool), save it as a list. The Crafting tab searches every reagent of a recipe.
- **Sale groups:** right-click a bag item on the Sell tab to group it; sell a group's items one after another.
- **Price history:** a small chart of the lowest price per day on the Search and Sell tabs.

### Data

- Rebuilt from the newest QuestieDB, CMaNGOS and Forever client (1.60.1.70753): three new class trainers (Shaman, Warrior, Hunter), ten more quests with nameplate marks, 124 mailboxes instead of 56, NPC places and factions corrected, and an NPC wrongly listed as an auctioneer is gone. Powderfuse Port has no flights in the current client, so it is no longer a flight master on the map or in directions.
- Nestie's data now follows its sources by itself: a weekly check rebuilds it whenever QuestieDB, CMaNGOS or the Forever client changes.

**Türkçe**

Harita katmanları, meslekler için beceri yolu, Zindan Rehberi'nin ve müzayedenin "sonra" listesi. İstemcinin ve CMaNGOS'un verisinden yazıldı, henüz oyunda test edilmedi: yanlış görünen bir şeyi ekran görüntüsüyle bildir.

### Harita (yeni)

- **Harita katmanları:** Nestie → Harita → **Harita katmanları**, ayrıca dünya haritasının kendi filtre menüsünde (sağ üst) **Nestie** altında. Her katman sen açana kadar kapalı; dikişsiz harita açık olsun olmasın oyunun haritasında çalışır.
- **Zindan girişleri:** bütün zindan ve raid girişleri, seviyene göre renkli (Rehberin renkleri), raidler kafatasıyla; Blackrock Dağı ve Ahn'Qiraj tek pin. Tık: Zindan Rehberi o zindanla; sağ tık: yol tarifi.
- Daha çok katman: **uçuş ustaları** (bilinenler renkli; tık yol tarifi verir), **gemiler** ve **zeplinler ve hava gemileri** (iskeleye tık karşı uca gider), **grubun** sınıf renkleriyle, dikişsiz haritada komşu bölgelerin **görev noktaları**, bölge haritalarında **kasaba hizmetleri**.
- **Harita araçları** (Nestie → Harita, sen açana kadar kapalı): haritadan bölge, zindan, uçuş ustası ve NPC ara; beni bul; notlu ve renkli **harita işaretleri** (Ctrl + tık; grupla, loncayla, hedefle ya da kodla paylaş); **kalem** (çiz, düz çizgi, ok, halka, raid işaretleri, altı mürekkep); bölge, seviyeleri, balıkçılık becerisi ve koordinatlar etiketi.
- **Yakında arazi ayrıntısı** (Nestie → Harita → Dikişsiz dünya haritası, sen açana kadar kapalı): en yakın zoom'larda boyalı haritanın yerini minimap'in arazi resimleri alır; oyunun haritası olmayan yerlerde de.
- **Kavisli rotalar:** gemiler, zeplinler ve hava gemileri gerçekten gittikleri yol boyunca çizilir; yeni **Uçuş yolları** katmanı uçuş ustalarının arasındaki uçuşları gösterir (iki ucunu da bildiklerin renkli).
- Keşfedilmemiş alanlar göster, karart ya da gizle; bölgeler arasında düz deniz; Nestie'nin pin'lerinin boyutu, hareket ederken soluklaşması, hangi haritadan itibaren göründüğü; pencereli haritanın boyutu. Uçuş süreleri kendi uçuşlarından öğrenilir.
- Dünya haritası pin'leri her zoom'da aynı boyda, sağ tık menülerini açıyor.

### Meslekler

- **Sınıra kadar yol:** beceri rehberinin altında, becerinden rütbenin sınırına bütün yol: hangi beceriden hangi tarif, kaç yapım, maliyeti, yolda eğitmenden öğrenilecek tarifler.

### Hizmetler

- Sen açana kadar gizli yeni kategoriler: **binicilik eğitmeni** (40 altında soluk), **ruh şifacısı**, **nadir yaratık** (seviyesiyle).

### Zindan Rehberi

- **Favoriler:** her kartta ve zindan sayfasında yıldız; favoriler ızgaranın başında.
- **Tarifler sekmesi:** zindanın düşürdüğü tarifler, mesleğe göre, gereken beceri ve biliyor musun.
- Harita sekmesinde katı bilinen bossların **pin'leri**.
- Dürbün menüsünde **Seviyene uygun zindan girişi**.

### Müzayede

- **İlanlarım:** birkaç ilanı (ya da altına inilenlerin hepsini) seç, iptal et: bir onaydan sonra her biri bir tık.
- **Alışveriş listeleri:** `;` ile birden çok eşyayı birlikte ara (linen; wool), liste olarak kaydet. Üretim sekmesi bir tarifin bütün malzemelerini arar.
- **Satış grupları:** Sat sekmesinde çanta eşyasına sağ tıkla gruba ekle; grubun eşyalarını sırayla sat.
- **Fiyat geçmişi:** Ara ve Sat'ta günlük en düşük fiyatın küçük grafiği.

### Veri

- En yeni QuestieDB, CMaNGOS ve Forever istemcisinden (1.60.1.70753) yeniden üretildi: üç yeni sınıf eğitmeni (Shaman, Warrior, Hunter), nameplate işaretli on görev daha, 56 yerine 124 posta kutusu, NPC konumları ve tarafları düzeltildi, yanlışlıkla müzayedeci sayılan bir NPC çıktı. Powderfuse Port'un güncel istemcide uçuşu yok; artık haritada ve yol tarifinde uçuş ustası değil.
- Nestie'nin verisi artık kaynaklarını kendisi takip ediyor: haftalık bir kontrol QuestieDB, CMaNGOS ya da Forever istemcisi değişince veriyi yeniden üretir.

## 2.2.0

Two big ones: the auction house, Nestie's way, and a seamless world map. Both were built from the Forever client's own files after the beta closed and have not been tested in the game yet: if something looks wrong, please leave a comment with a screenshot and the `/nestie debug auction` or `/nestie debug map` output.

### Auctions (new)

- **Window:** at an auctioneer Nestie's window opens over the game's, the same size and place. **Blizzard** switches to the game's window and a **Nestie** button under it brings Nestie's back. Nestie → Auctions → `Open Nestie first` turns it off.
- **Search:** find an item, see its listings cheapest first and whether the price is cheap or dear against its history; buy in two clicks (the server's price, then Confirm).
- **Sell:** your bags' items with what they are worth; pick one (or drop it on the form) and the price starts just under the lowest listing; quantity, duration, deposit; Post.
- **My auctions:** what you have up, what sold, which ones someone undercut; cancel in two clicks.
- **Scan:** a full scan of the whole auction house (every 15 minutes, as the server allows) and a quick scan any time; prices seen while browsing are kept too. Choose what happens when the auction house opens.
- **Tooltips:** the auction price on every item, how old it is, the mean of the last days, and with Shift the price of the whole stack.
- **Crafting:** the profession window shows a recipe's cost, the value of what it makes (after the 5% cut) and the profit; vendor prices for thread and vials are learned at vendors. The Crafting tab lists your recipes, the most profitable first.
- With Auctionator installed both work; the Auctions page says so and can let Auctionator come first.

### Seamless world map (new, off until you turn it on)

- **The map:** Nestie → Map. The game's own world map (M) becomes one map: zoom toward the cursor with the wheel, from the whole world down to the streets; drag from zone to zone and let go, it glides on. Zones blend into each other with their own art at the borders; the continents and capitals fade in as you get closer. Clicking a zone glides into it, right-click glides out. The map opens where you left it, or on you.
- **Find me:** a key binding (Key Bindings → AddOns → "Seamless map: find me") and a middle-click on the map glide to you.
- **Pins on it:** your tracked services show from every zone in view, and Shift + right-click on any zone starts directions there.
- **Settings:** deepest zoom, wheel speed, glide after dragging, where the map opens.
- **OpenMap and other map addons:** while OpenMap, ZMap, WanderMap, Forever Simple World Map, Magnify or PatchToolsMaps is installed, Nestie's seamless map waits and says so (a yellow band on the Map page, one chat line). With OpenMap, Nestie's world map pins and Shift + right-click work on OpenMap's map instead (Settings → Compatibility turns that off).

**Türkçe**

İki büyük yenilik: Nestie usulü müzayede ve dikişsiz dünya haritası. İkisi de Forever istemcisinin kendi dosyalarından, beta kapandıktan sonra yazıldı ve henüz oyunda test edilmedi: bir şey yanlış görünürse ekran görüntüsü ve `/nestie debug auction` ya da `/nestie debug map` çıktısıyla yorum bırak.

### Müzayede (yeni)

- **Pencere:** müzayedecide Nestie'nin penceresi oyununkinin üstünde, aynı yerde ve boyutta açılır. **Blizzard** oyunun penceresine geçer, altındaki **Nestie** düğmesi geri getirir. Nestie → Müzayede → `Önce Nestie açılsın` ile kapatılır.
- **Ara:** bir eşyayı bul, ilanlarını en ucuzu başta gör, fiyat geçmişine göre ucuz mu pahalı mı; iki tıkla al (sunucunun fiyatı, sonra Onayla).
- **Sat:** çantandaki eşyalar ve değerleri; birini seç (ya da forma bırak), fiyat en düşük ilanın biraz altından başlar; adet, süre, depozito; İlana koy.
- **İlanlarım:** satıştakiler, satılanlar, altında kalanlar; iki tıkla iptal.
- **Tarama:** bütün müzayedenin tam taraması (sunucunun izin verdiği gibi 15 dakikada bir) ve her an hızlı tarama; gezinirken görülen fiyatlar da kaydedilir. Müzayede açılınca ne olacağını sen seç.
- **Tooltip:** her eşyada müzayede fiyatı, ne kadar eski olduğu, son günlerin ortalaması ve Shift ile bütün yığının fiyatı.
- **Meslekler:** meslek penceresinde tarifin maliyeti, ürünün değeri (%5 kesintiden sonra) ve kâr; iplik ve şişe gibi satıcı fiyatları satıcılarda öğrenilir. Üretim sekmesi tariflerini en kârlısı başta listeler.
- Auctionator kuruluyken ikisi de çalışır; Müzayede sayfası bunu söyler ve önce Auctionator'ın açılmasına izin verebilir.

### Dikişsiz dünya haritası (yeni, sen açana kadar kapalı)

- **Harita:** Nestie → Harita. Oyunun kendi dünya haritası (M) tek parça olur: tekerlekle imlece doğru, bütün dünyadan sokaklara kadar yakınlaş; bölgeden bölgeye sürükle ve bırak, kaymaya devam eder. Bölgeler sınırlarda kendi resimleriyle birbirine karışır; yaklaştıkça kıtalar ve başkentler kararak gelir. Bir bölgeye tıkla, kayarak girer; sağ tık, kayarak çıkar. Harita bıraktığın yerde ya da senin üstünde açılır.
- **Beni bul:** bir kısayol (Kısayollar → AddOns → "Haritada beni bul") ve haritada orta tık sana kayar.
- **Pin'ler:** takip ettiğin hizmetler ekrandaki her bölgeden görünür; herhangi bir bölgeye Shift + sağ tık oraya yol tarifini başlatır.
- **Ayarlar:** en derin zoom, tekerlek hızı, bırakınca kayma, haritanın nerede açılacağı.
- **OpenMap ve diğer harita addonları:** OpenMap, ZMap, WanderMap, Forever Simple World Map, Magnify ya da PatchToolsMaps kuruluyken Nestie'nin dikişsiz haritası bekler ve bunu söyler (Harita sayfasında sarı bant, sohbette tek satır). OpenMap'le Nestie'nin dünya haritası pin'leri ve Shift + sağ tık OpenMap'in haritasında çalışır (Ayarlar → Uyumluluk'tan kapatılır).

## 2.0.0

A new window. Every feature works as before and none of your settings change: things are only easier to find. Built after the Forever beta closed, so it hasn't been tested in the game yet. If something breaks, please leave a comment with the error and `/nestie debug` output.

- **Overview (new):** the first page you see each session: the nearest repair, food, flight master and class trainer with distance and a waypoint button, suggestions for you (weapons you can learn, a dungeon for your level), and every feature with its switch.
- **Sidebar:** three groups, Explore · Character · Utility, in a list that scrolls instead of making the window taller. Weapons shows how many weapons you can learn. Support and the version moved to the footer, which also shows your active waypoint with a button to clear it.
- **Search:** a search box in the header finds any setting, the nearest service (click for a waypoint) and any page as you type. Arrow keys and Enter work; the setting you pick lights up. `/nestie search repair` does the same.
- **Reminders (new page):** every reminder in one place, each with its own switch, plus how long notes stay on screen. Right-click a note to turn its reminder off. Module pages link here.
- **Screen (new page):** Info Bar, Threat, Damage numbers and Game bars as tabs of one page. The Info Bar tab opens with a live preview: drag to reorder, click to hide. The Threat tab shows a sample meter while yours is off.
- **Layout mode:** move everything Nestie puts on your screen at once, even what isn't showing right now, with an optional grid. From the Screen page, the minimap button's menu or `/nestie move`.
- **Cleaner pages:** a feature you have off shows only its name and one line about it; long pages keep their title in place and jump to a section with chips; descriptions are no longer cut short; when another addon does the same job, a yellow band says so with a button to turn off Nestie's side.
- **Page settings:** Weapons, Services and Dungeons keep their settings behind a ⚙ on their own page. Settings has five tabs.
- **First run:** after the language, choose Simple, Recommended or "I'll choose". Recommended turns on auto-repair, junk selling, quest marks on nameplates, the Info Bar, the missing buff reminder and the damage numbers font. Players who already use Nestie don't see this.
- **New names:** Skills is now **Buffs** (a tab of Reminders), Interface is **Game bars**, Combat Text is **Damage numbers**.

**Türkçe**

Yeni bir pencere. Bütün özellikler eskisi gibi çalışır, ayarlarından hiçbiri değişmez: sadece aradığını bulmak kolaylaştı. Forever betası kapandıktan sonra yazıldı, bu yüzden henüz oyunda test edilmedi. Bir şey bozulursa hata metni ve `/nestie debug` çıktısıyla yorum bırak.

- **Genel bakış (yeni):** her oturumda ilk gördüğün sayfa: en yakın tamirci, yiyecek, uçuş ustası ve sınıf eğitmeni (mesafe ve waypoint düğmesiyle), sana öneriler (öğrenebileceğin silahlar, seviyene uygun zindan) ve her özellik anahtarıyla.
- **Kenar çubuğu:** üç grup, Keşif · Karakter · Araçlar; pencereyi uzatmak yerine kendi içinde kayan bir liste. Silahlar öğrenebileceğin silah sayısını gösterir. Destek ve sürüm footer'a indi; footer artık aktif waypoint'ini ve onu kaldıran düğmeyi de gösterir.
- **Arama:** başlıktaki kutu yazdıkça her ayarı, en yakın hizmeti (tıkla, waypoint kurulsun) ve her sayfayı bulur. Ok tuşları ve Enter çalışır; seçtiğin ayar parlar. `/nestie ara tamir` de aynısını yapar.
- **Hatırlatıcılar (yeni sayfa):** bütün hatırlatıcılar tek yerde, her birinin kendi anahtarı; bildirimlerin ekranda ne kadar kalacağı da burada. Bir bildirime sağ tıkla, hatırlatıcısını kapat. Modül sayfaları buraya bağlanır.
- **Ekran (yeni sayfa):** Bilgi çubuğu, Tehdit, Hasar sayıları ve Oyun çubukları tek sayfanın sekmeleri. Bilgi çubuğu sekmesi canlı önizlemeyle açılır: sürükleyerek sırala, tıklayarak gizle. Tehdit sekmesi sayacın kapalıyken örnek bir sayaç gösterir.
- **Yerleşim modu:** Nestie'nin ekrana koyduğu her şeyi, şu an görünmeyenleri de, birden taşı; istersen ızgarayla. Ekran sayfasından, minimap butonunun menüsünden veya `/nestie move` ile.
- **Daha sade sayfalar:** kapalı bir özellik sadece adını ve tek satır açıklamasını gösterir; uzun sayfalarda başlık yerinde kalır, çiplerle bölüme atlanır; açıklamalar artık yarıda kesilmez; başka bir addon aynı işi yapıyorsa sarı bir bant söyler ve Nestie'nin tarafını kapatan bir düğme sunar.
- **Sayfa ayarları:** Silahlar, Hizmetler ve Zindanlar'ın ayarları kendi sayfalarındaki ⚙'nin arkasında. Ayarlar beş sekme.
- **İlk kurulum:** dilden sonra Sade, Önerilen veya "Kendim seçeceğim". Önerilen otomatik tamiri, çöp satışını, nameplate görev işaretini, bilgi çubuğunu, eksik buff hatırlatıcısını ve hasar sayıları fontunu açar. Nestie'yi zaten kullananlar bunu görmez.
- **Yeni adlar:** Yetenekler artık **Bufflar** (Hatırlatıcılar'ın sekmesi), Arayüz **Oyun çubukları**, Savaş Yazısı **Hasar sayıları**.

## 1.5.0

New features. They were built after the Forever beta closed, so they haven't been tested in the game yet. Almost all of them are off until you turn them on, each with its own switch. If something breaks, please leave a comment with the error and `/nestie debug` output.

- **Professions (new page):**
  - **One-key fishing:** bind one key in the page; it casts, and when the fish bites the same key hooks it.
  - **Sound enhancer:** while you fish, the game's other sounds go quiet so you hear the bobber's splash; your volumes come back after.
  - **Gathering sessions:** a small window for fishing, mining, herbalism and skinning: time, catches, their value (Auctionator's price if you have it, otherwise the vendor's) and your skill gain, with a history of past sessions.
  - **Lure reminder**, **where to fish** (what each area gives and where the schools appear, with waypoints) and a **skill-up guide** beside the profession window (the cheapest recipes you know that still give points).
- **Conveniences:** decline duels, accept group invites from friends or your guild, accept resurrection, confirm bind-on-pickup loot when you're alone; the best food and drink for your level at a vendor; keep at least some gold when auto-repairing; settings per character, and quick switches in the minimap button's menu.
- **Services:** nearest auctioneer, mailbox and pet trainer; trainers who can teach your next profession rank come first.
- **Weapon Trainers:** a "Weapon trainers by weapon" submenu in the tracking menu, and a note at the weapon master: what you can learn here and what elsewhere.
- **Direction pill:** your arrival time.
- **Gamepad:** move around the Nestie window with a controller.
- **Support page:** a thank-you card for supporters who agreed to be listed (alphabetical, no amounts).
- **Combat Text:** the size and motion of the damage numbers now go back to the game's every time you log out, and come back when you log in, so nothing stays behind if you remove Nestie.

**Türkçe**

Yeni özellikler. Forever betası kapandıktan sonra yazıldı, bu yüzden henüz oyunda test edilmedi. Neredeyse hepsi sen açana kadar kapalı, her birinin kendi anahtarı var. Bir şey bozulursa hata metni ve `/nestie debug` çıktısıyla yorum bırak.

- **Meslekler (yeni sayfa):**
  - **Tek tuşla balık:** sayfadan bir tuş ata; olta atar, balık vurunca aynı tuş çeker.
  - **Ses güçlendirici:** balık tutarken oyunun diğer sesleri kısılır, şamandıranın sesini duyarsın; ses ayarların sonra geri gelir.
  - **Toplama oturumu:** balıkçılık, madencilik, bitki toplama ve deri yüzme için küçük bir pencere: süre, toplananlar, değerleri (varsa Auctionator fiyatı, yoksa satıcı fiyatı) ve beceri artışın; geçmiş oturumlarla.
  - **Yem hatırlatıcısı**, **nerede tutulur** (her bölgenin verdikleri ve balık sürülerinin çıktığı yerler, waypoint ile) ve meslek penceresinin yanında **beceri rehberi** (bildiğin tariflerden hâlâ puan veren en ucuzları).
- **Kolaylıklar:** düelloları reddet, arkadaşlarından veya loncandan gelen grup davetlerini kabul et, diriltmeyi kabul et, yalnızken alınca bağlanan ganimeti onayla; satıcıda seviyene uygun en iyi yiyecek ve içecek; otomatik tamirde en az bir miktar altın bırak; karakter başına ayarlar ve minimap butonunun menüsünde hızlı anahtarlar.
- **Hizmetler:** en yakın müzayedeci, posta kutusu ve evcil hayvan eğitmeni; sonraki meslek rütbeni öğretebilen eğitmenler önce gelir.
- **Silah Eğitmenleri:** dürbün menüsünde "Silaha göre silah eğitmenleri" alt menüsü ve silah ustasında not: burada ne öğrenebilirsin, ne başka yerde.
- **Yön oku:** varış süren.
- **Gamepad:** Nestie penceresinde kolla gezinme.
- **Destek sayfası:** listelenmeyi kabul eden destekçilere teşekkür kartı (alfabetik, tutarsız).
- **Savaş Yazısı:** hasar sayılarının boyutu ve hareketi artık her çıkışta oyunun değerine döner, girişte yeniden gelir; Nestie'yi kaldırırsan geride bir şey kalmaz.

## 1.4.0

A new feature. It was built after the Forever beta closed, so it hasn't been tested in the game yet. If something breaks, please leave a comment with the error and `/nestie debug combattext` output.

- **Combat Text:** clearer, better-looking damage numbers. Pick a font for the numbers over your targets and for the combat text in the middle of the screen (Anton, Russo One, Bangers, Archivo Black or Inter), make them bigger, and have them rise straight up instead of flying off to the sides. A preview shows the font before you pick it. It's off until you turn it on in the Nestie window (Combat Text page), and turning it off gives the game's own look back. The font of the numbers over your targets shows after you log out to the character screen and back in; the rest applies at once.

**Türkçe**

Yeni bir özellik. Forever betası kapandıktan sonra yazıldı, bu yüzden henüz oyunda test edilmedi. Bir şey bozulursa hata metni ve `/nestie debug combattext` çıktısıyla yorum bırak.

- **Savaş Yazısı:** daha okunur, daha güzel hasar sayıları. Hedeflerinin üstündeki sayılar ve ekranın ortasındaki savaş yazın için bir font seç (Anton, Russo One, Bangers, Archivo Black veya Inter), sayıları büyüt, yanlara savrulmadan düz yukarı çıksınlar. Önizleme fontu seçmeden önce gösterir. Nestie penceresinde (Savaş Yazısı sayfası) sen açana kadar kapalıdır; kapatınca oyunun kendi görünümü geri gelir. Hedeflerin üstündeki sayıların fontu karakter ekranına çıkıp tekrar girince görünür; gerisi anında uygulanır.

## 1.3.0

- **Dungeon Journal: drop chances.** Every boss item now shows how often it drops, under the item ("One-Hand · Sword · 20% chance"), and its tooltip says where the number comes from. The chances come from the CMaNGOS classic database (patch 1.12) and count one kill and the boss's chest; Forever's new items and items only QuestieDB knows show none. If Forever's chances look different, please tell us in the comments.

**Türkçe**

- **Zindan Rehberi: düşme oranları.** Bossların her eşyası artık ne sıklıkla düştüğünü eşyanın altında gösterir ("Tek el · Kılıç · %20 şans"); tooltip'i sayının nereden geldiğini söyler. Oranlar CMaNGOS klasik veritabanından (yama 1.12) gelir ve bir öldürme ile bossun sandığını sayar; Forever'ın yeni eşyalarında ve sadece QuestieDB'nin bildiği eşyalarda oran yok. Forever'da oranlar farklı görünüyorsa yorumlarda haber ver.

## 1.2.1

- **Dungeon Journal:** bosses that had no loot list now have one, and short lists are complete: Molten Core, Onyxia's Lair, Blackwing Lair, Zul'Gurub, both Ahn'Qiraj raids, Naxxramas (The Four Horsemen), Scholomance, Stratholme, Dire Maul, Zul'Farrak and the Sunken Temple. The loot of Majordomo Executus's cache, the Four Horsemen's chest and the Chest of The Seven shows under the boss. This loot comes from the CMaNGOS classic database (patch 1.12); if Forever drops something else, please tell us in the comments.
- Settings → About and the Dungeon Journal now credit CMaNGOS.

**Türkçe**

- **Zindan Rehberi:** ganimet listesi olmayan bossların artık listesi var, kısa listeler de tamamlandı: Molten Core, Onyxia's Lair, Blackwing Lair, Zul'Gurub, iki Ahn'Qiraj raid'i, Naxxramas (The Four Horsemen), Scholomance, Stratholme, Dire Maul, Zul'Farrak ve Sunken Temple. Majordomo Executus'un sandığı, Four Horsemen'in sandığı ve Chest of The Seven'ın ganimeti bossun altında görünür. Bu ganimet CMaNGOS klasik veritabanından (yama 1.12) gelir; Forever'da başka bir şey düşüyorsa yorumlarda haber ver.
- Ayarlar → Hakkında ve Zindan Rehberi artık CMaNGOS'a da atıf yapıyor.

## 1.2.0

A new page for supporting Nestie. It was built after the Forever beta closed, so it hasn't been tested in the game yet. If something breaks, please leave a comment with the error and `/nestie debug` output.

- **Support page:** in the Nestie window, above Settings. Nestie stays free, and every feature is for everyone. If you'd like to support its development, the page has Buy Me a Coffee and a USDT (Tron TRC-20) address: the button opens the link or address selected, and Ctrl+C copies it. Nestie never asks on its own (no popups, no chat messages). To take it off the sidebar, go to Settings → About; `/nestie support` still opens it.

**Türkçe**

Nestie'ye destek olmak için yeni bir sayfa. Forever betası kapandıktan sonra yazıldı, bu yüzden henüz oyunda test edilmedi. Bir şey bozulursa hata metni ve `/nestie debug` çıktısıyla yorum bırak.

- **Destek sayfası:** Nestie penceresinde, Ayarlar'ın üstünde. Nestie ücretsiz kalıyor ve her özelliği herkese açık. Geliştirilmesine destek olmak istersen sayfada Buy Me a Coffee ve bir USDT (Tron TRC-20) adresi var: buton linki veya adresi seçili açar, Ctrl+C ile kopyalarsın. Nestie kendiliğinden hiçbir şey istemez (popup yok, sohbet mesajı yok). Kenar çubuğundan kaldırmak için Ayarlar → Hakkında; `/nestie support` ile yine açılır.

## 1.1.0

Two new features. Both were built after the Forever beta closed, so they haven't been tested in the game yet. If something breaks, please leave a comment with the error and `/nestie debug` output.

- **Dungeon Journal:** every dungeon and raid in a window of its own, a picture card for each, grouped by your level; Forever's new dungeons are marked. A dungeon's page has its bosses (portrait and 3D model), loot with upgrade marks from the Gear module, every dungeon quest with its chain and where it starts, and the dungeon map. Open it from the Nestie window, the minimap tracking menu, a key binding or `/nestie dungeons`. Some bosses, mostly in raids, don't have a loot list yet.
- **Step-by-step routes:** Nestie's waypoints now follow the fastest route: walking, flying, or by boat, zeppelin or airship. The direction pill shows the current step; click it to see every step with an estimated time. Shift + right-click on the world map gives directions to that spot. Settings → Waypoint.

**Türkçe**

İki yeni özellik. İkisi de Forever betası kapandıktan sonra yazıldı, bu yüzden henüz oyunda test edilmedi. Bir şey bozulursa hata metni ve `/nestie debug` çıktısıyla yorum bırak.

- **Zindan Rehberi:** her zindan ve raid kendi penceresinde, her biri için resimli bir kart, seviyene göre gruplu; Forever'ın yeni zindanları işaretli. Zindan sayfasında bosslar (portre ve 3D model), Ekipman modülünün yükseltme işaretleriyle ganimet, zinciri ve başladığı yerle her zindan görevi ve zindan haritası var. Nestie penceresinden, minimap'in dürbün menüsünden, bir kısayol tuşuyla veya `/nestie dungeons` ile açılır. Bazı bossların (çoğu raid'lerde) ganimet listesi henüz yok.
- **Adım adım yol tarifi:** Nestie'nin waypoint'leri artık en hızlı rotayı izler: yürüyerek, uçarak, gemiyle, zeplinle veya hava gemisiyle. Yön oku o anki adımı gösterir; tıklayınca bütün adımlar tahmini süreleriyle açılır. Dünya haritasında Shift + sağ tık oraya yol tarifi verir. Ayarlar → Waypoint.

## 1.0.0

First release, for the World of Warcraft: Forever launch. Built and tested on the Forever beta client (Interface 16001). If something breaks, please leave a comment with the error and `/nestie debug` output.

- **Weapon Trainers:** weapons your class can use but hasn't learned yet, and the nearest trainer for each.
- **Services:** nearest class trainer, repair, food & drink vendor and profession trainer, right from the minimap tracking menu. Minimap and world map pins, edge arrows, one-click waypoints (TomTom if installed) and Nestie's own direction pill. Reminders when new spells or profession ranks are waiting.
- **Conveniences:** auto repair, sell junk, fast loot, mailbox "Take all".
- **Quests:** auto accept and turn in (you still pick between rewards), quest marks on nameplates, a coin on the reward that sells for most.
- **Info Bar:** coordinates, gold, durability, latency and FPS in one movable bar.
- **Skills:** missing buff reminder.
- **Threat:** threat meter styled like the game's damage meter, with an aggro warning.
- **Gear:** upgrade percentage per talent spec in item tooltips, green arrows on upgrades, Pawn scale import.
- **Interface:** hide the bag bar and micro menu, or show them on mouseover.
- Fully localized in English and Turkish, switchable without a reload.

**Türkçe**

World of Warcraft: Forever çıkışı için ilk sürüm. Forever beta istemcisinde (Interface 16001) yazıldı ve test edildi. Bir şey bozulursa hata metni ve `/nestie debug` çıktısıyla yorum bırak.

- **Silah Eğitmenleri:** sınıfının kullanabildiği ama henüz bilmediğin silahlar ve her biri için en yakın eğitmen.
- **Hizmetler:** en yakın sınıf eğitmeni, tamirci, yiyecek ve içecek satıcısı, meslek eğitmeni; doğrudan minimap'in dürbün menüsünden. Minimap ve dünya haritası pin'leri, kenar okları, tek tıkla waypoint (TomTom varsa TomTom) ve Nestie'nin kendi yön oku. Yeni büyüler veya meslek seviyeleri seni beklediğinde hatırlatma.
- **Kolaylıklar:** otomatik tamir, çöp satışı, hızlı yağma, posta kutusunda "Hepsini al".
- **Görevler:** otomatik kabul ve teslim (ödüller arasında seçimi sen yaparsın), nameplate'te görev işareti, en pahalıya satılan ödülde bir altın.
- **Bilgi çubuğu:** koordinat, para, dayanıklılık, gecikme ve FPS tek taşınabilir çubukta.
- **Yetenekler:** eksik buff hatırlatıcısı.
- **Tehdit:** oyundaki hasar sayacı görünümünde tehdit sayacı ve aggro uyarısı.
- **Ekipman:** eşya tooltip'inde her yetenek ağacı için yükseltme yüzdesi, yükseltmelerde yeşil ok, Pawn ölçeği içe aktarma.
- **Arayüz:** çanta çubuğunu ve mikro menüyü gizle ya da fare üstündeyken göster.
- Tam Türkçe ve İngilizce; dil `/reload` olmadan değişir.

## 1.0.0-beta.1

Pre-release uploaded for CurseForge review; same features as 1.0.0. / CurseForge incelemesi için yüklenen ön sürüm; özellikler 1.0.0 ile aynı.
