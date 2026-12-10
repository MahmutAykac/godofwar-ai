# Külden Doğan: Arkon'un Öfkesi

Godot 4.6 (GDScript) ile yapılan, 3. şahıs kameralı mitolojik hack-and-slash oyunu.
Tüm modeller primitive'lerden, dokular prosedürel olarak, sesler ise kodla sentezlenerek üretilir. Harici asset kullanılmaz.

## Çalıştırma
Godot 4.6 ile `project.godot` dosyasını açıp F5'e basın.

## Kontroller
| Tuş | Eylem |
|---|---|
| WASD / Shift | Hareket / Koşma |
| Space | Zıplama (çift zıplama) |
| Sol tık | Hafif saldırı (3'lü kombo), havada hava kombosu |
| Sağ tık | Ağır zincir saldırısı; kombo içinde havaya kaldırma |
| Ctrl (havada) | Yere çakılma |
| Q | Yuvarlanma |
| E | Blok / zamanında basılırsa Mükemmel Savuşturma |
| E + Sağ tık | Alev Girdabı (Zincir Sanatı 2. seviye) |
| R | Öfke Modu |
| F | Etkileşim / İnfaz |
| Tab / Orta tık | Kilitlenme |
| Esc | Duraklat |

Gamepad (Xbox/PS) desteklenir.

## Durum
- [x] 1. Aşama: karakter, kamera, kontroller, savaş, İskelet Asker, test arenası
- [x] 2. Aşama: Bölüm 1 (Yanık Tapınak) + Dev Kiklop
- [x] 3. Aşama: Bölüm 2 (Yeraltı Nehri + Ölüler Kraliçesi), Bölüm 3 (Olimpos Kapısı + Savaş Tanrısı), Okçu, Harpiya, Minotor, Gölge Ruhu, Bronz Muhafız, final ve jenerik
- [x] 4. Aşama: sunaklarda yetenek ağacı (4 dal, 4. kombo, Alev Girdabı), ayarlar (ses, müzik, fare, ters kamera, grafik kalitesi), cila

## Testler
Ekransız duman testleri (ayrı bir test kayıt dosyası kullanır, gerçek kaydı değiştirmez):

```
Godot --headless --path . -- --smoke    # 1-2. Aşama
Godot --headless --path . -- --smoke3   # 3. Aşama
Godot --headless --path . -- --smoke4   # 4. Aşama
```
