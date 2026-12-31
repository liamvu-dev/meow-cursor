[English](README.md) | [繁體中文](README.zh-Hant.md) | [简体中文](README.zh-Hans.md) | [日本語](README.ja.md) | **ไทย** | [한국어](README.ko.md) | [Español](README.es.md)

# Meow Cursor

แอปที่เปลี่ยนตัวชี้เมาส์ให้เป็นแมวของคุณเอง ใช้ได้ทั้งบน Mac และ Windows

สร้างแมวของคุณเองได้ ปรับได้ทั้งสีขน ลาย และรูปร่าง และมีแมวในตัวให้เลือกใช้ได้ทันที 13 แบบ

ขยับเมาส์ แมวก็วิ่งตาม คลิก แมวก็ยื่นเท้าหน้ามาแตะ ลูกศรเดิมจะกลายเป็นจุดเลเซอร์สีแดง จุดอยู่ตรงไหนก็คลิกตรงนั้น

**fork นี้**วาดแมวบน Mac ใหม่ให้เป็นแมวชิบิตัวกลม หัวโต (ค่าเริ่มต้นสีดำล้วน ขอบสติกเกอร์สีขาวหนา ตาเป็นวงแหวน) และปรับท่าทางให้เข้ากับขาสั้น ๆ ดูความต่างจากต้นฉบับได้ที่ [FORK.md](FORK.md) fork นี้ยังไม่มีไฟล์ให้ดาวน์โหลด กรุณาสร้างแอป Mac จากซอร์สตามด้านล่าง ส่วนเวอร์ชัน Windows ใน repo นี้ยังเป็นแบบต้นฉบับ

**Mac:** macOS 14 ขึ้นไป ใช้ได้ทั้ง Apple Silicon และ Intel · [วิธีติดตั้ง](#ติดตั้งบน-mac)

**Windows (แบบต้นฉบับ):** Windows 11 แบบ 64 บิต · [วิธีติดตั้ง](#ติดตั้งบน-windows)

![แมวสามสีบิดขี้เกียจบนเดสก์ท็อป กดปุ่ม เข็นไหมพรม มีหัวใจลอยขึ้นมา แล้วนั่งลงเลียอุ้งเท้า](docs/images/readme/hero.gif)

- วาดลายเองได้ ปรับสีและรูปร่างได้ด้วย ตาสองข้างใช้คนละสีก็ได้
- สร้างแมวที่บ้านของคุณจากรูปถ่าย แล้วบันทึกเป็นไฟล์แชร์ให้เพื่อนได้
- มี 14 ท่าทาง คลิก ลาก เลื่อน หรือปรับเสียง แมวจะตอบสนองไม่เหมือนกัน ถ้าปล่อยเมาส์ไว้เฉย ๆ แมวจะนั่ง เลียขน แล้วก็หลับไป
- ไม่ต้องเชื่อมต่ออินเทอร์เน็ต และไม่ขอสิทธิ์ใด ๆ จากระบบ
- รองรับเจ็ดภาษา: ไทย อังกฤษ จีนตัวเต็ม จีนตัวย่อ ญี่ปุ่น เกาหลี และสเปน ค่าเริ่มต้นใช้ภาษาเดียวกับระบบ และเปลี่ยนเองได้

## สร้างแมวของคุณเอง

![เลือกสีในแผงควบคุม วาดลายสีส้มและสีดำบนแมวขาว หมุนแมวไปวาดอีกด้าน แล้วแมวตัวนั้นก็กลายเป็นตัวชี้เมาส์](docs/images/readme/paint/th.gif)

ในหน้า “สีขน” คลิก “เริ่มวาด” เลือกสีและขนาดพู่กัน แล้ววาดบนตัวแมวได้เลย หมุนแมวไปวาดด้านหลังและด้านข้างได้ ซูมเข้าไปวาดรายละเอียดได้ และถ้าวาดผิดก็เลิกทำได้

- **เปลี่ยนสี**: เปลี่ยนสีพื้น ลาย ตา และจมูกได้ ใส่ปลอกคอและกระดิ่งได้ด้วย
- **ปรับรูปร่าง**: มีรูปร่างสำเร็จ 4 แบบ และการตั้งค่าให้เป็นแบบของคุณ 11 อย่าง
- **แชร์ให้เพื่อน**: บันทึกเป็นไฟล์แล้วส่งไป เพื่อนก็จะได้แมวแบบเดียวกัน ดูที่ [แชร์แมวของคุณ](#แชร์แมวของคุณ)

## ท่าทาง

**คลิกและลาก**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/pawL.gif" width="150" alt="ตบซ้าย"><br><b>ตบซ้าย</b><br>คลิกซ้าย</td>
<td align="center"><img src="docs/images/readme/actions/pawR.gif" width="150" alt="ตบขวา"><br><b>ตบขวา</b><br>คลิกขวา</td>
<td align="center"><img src="docs/images/readme/actions/both.gif" width="150" alt="กางแขน"><br><b>กางแขน</b><br>คลิกปุ่มกลาง</td>
<td align="center"><img src="docs/images/readme/actions/drag.gif" width="150" alt="เข็นไหมพรม"><br><b>เข็นไหมพรม</b><br>กดค้างแล้วลาก</td>
</tr>
</table>

**เลื่อน เขย่า และอื่น ๆ**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/roll.gif" width="150" alt="ม้วนตัวกลม"><br><b>ม้วนตัวกลม</b><br>เลื่อนล้อเมาส์</td>
<td align="center"><img src="docs/images/readme/actions/meow.gif" width="150" alt="ร้องเหมียว"><br><b>ร้องเหมียว</b><br>ปรับเสียง</td>
<td align="center"><img src="docs/images/readme/actions/purr.gif" width="150" alt="ครางหมุนตัว"><br><b>ครางหมุนตัว</b><br>เขย่าเบา ๆ</td>
<td align="center"><img src="docs/images/readme/actions/dizzy.gif" width="150" alt="มึนจนล้ม"><br><b>มึนจนล้ม</b><br>เขย่าแรง ๆ</td>
<td align="center"><img src="docs/images/readme/actions/load.gif" width="150" alt="ตาหมุนวน"><br><b>ตาหมุนวน</b><br>ระบบไม่ว่าง</td>
</tr>
</table>

**เมื่อไม่ขยับเมาส์**

<table>
<tr>
<td align="center"><img src="docs/images/readme/actions/sit.gif" width="150" alt="นั่ง"><br><b>นั่ง</b><br>หยุดขยับ</td>
<td align="center"><img src="docs/images/readme/actions/groom.gif" width="150" alt="เลียขน"><br><b>เลียขน</b><br>นั่งสักพัก</td>
<td align="center"><img src="docs/images/readme/actions/lie.gif" width="150" alt="หมอบ"><br><b>หมอบ</b><br>นานขึ้นอีกนิด</td>
<td align="center"><img src="docs/images/readme/actions/sleep.gif" width="150" alt="หลับ"><br><b>หลับ</b><br>ปล่อยทิ้งไว้</td>
<td align="center"><img src="docs/images/readme/actions/stretch.gif" width="150" alt="บิดขี้เกียจ"><br><b>บิดขี้เกียจ</b><br>ตอนตื่น</td>
</tr>
</table>

ขยับเมาส์ไปทางไหน แมวก็เดินไปทางนั้น ถ้าขยับเร็วแมวจะวิ่ง เมื่ออยู่บนปุ่มหรือลิงก์ จุดเลเซอร์จะใหญ่ขึ้นและมีวงแหวนล้อมรอบ เมื่ออยู่บนข้อความ จะกลับเป็นเคอร์เซอร์ข้อความปกติ

เครื่องหมายจุดคลิกเลือกได้ระหว่างจุดเลเซอร์ อุ้งเท้า หรือลูกศร หรือจะไม่แสดงก็ได้

เมื่อดูวิดีโอแบบเต็มจอ แมวจะซ่อนเอง และกลับมาเมื่อหยุดวิดีโอชั่วคราวหรือออกจากเต็มจอ ถ้าไม่อยากให้แมวติดในภาพหน้าจอ ให้เปิด “ซ่อนแมวในภาพหน้าจอ” ในหน้า “ลองท่าทาง” เมื่อเปิดไว้ การอัดหน้าจอและการแชร์หน้าจอก็จะไม่เห็นตัวชี้ด้วย

## สีขน

<table>
<tr>
<td align="center"><img src="docs/images/readme/coats/white.png" height="120" alt="แมวขาว"><br>แมวขาว</td>
<td align="center"><img src="docs/images/readme/coats/black.png" height="120" alt="แมวดำ"><br>แมวดำ</td>
<td align="center"><img src="docs/images/readme/coats/grey.png" height="120" alt="แมวเทา"><br>แมวเทา</td>
<td align="center"><img src="docs/images/readme/coats/tuxedo.png" height="120" alt="ทักซิโด้"><br>ทักซิโด้</td>
<td align="center"><img src="docs/images/readme/coats/greywhite.png" height="120" alt="แมวเทาขาว"><br>แมวเทาขาว</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/cow.png" height="120" alt="แมวลายวัว"><br>แมวลายวัว</td>
<td align="center"><img src="docs/images/readme/coats/orange.png" height="120" alt="แมวส้ม"><br>แมวส้ม</td>
<td align="center"><img src="docs/images/readme/coats/orangewhite.png" height="120" alt="แมวส้มขาว"><br>แมวส้มขาว</td>
<td align="center"><img src="docs/images/readme/coats/tabby.png" height="120" alt="แมวลายเสือ"><br>แมวลายเสือ</td>
<td align="center"><img src="docs/images/readme/coats/silver.png" height="120" alt="ลายเสือเงิน"><br>ลายเสือเงิน</td>
</tr>
<tr>
<td align="center"><img src="docs/images/readme/coats/calico.png" height="120" alt="แมวสามสี"><br>แมวสามสี</td>
<td align="center"><img src="docs/images/readme/coats/tortie.png" height="120" alt="แมวกระ"><br>แมวกระ</td>
<td align="center"><img src="docs/images/readme/coats/siamese.png" height="120" alt="วิเชียรมาศ"><br>วิเชียรมาศ</td>
</tr>
</table>

มีสีขนในตัว 13 แบบ ใช้ได้ทันที หรือเลือกแบบที่ใกล้เคียงที่สุดแล้วปรับต่อก็ได้ ลายแต่ละจุดเปิดหรือปิดแยกกันได้

## แผงควบคุม

เปิดแผงควบคุมจากหน้าแมว ซึ่งบน Mac อยู่ที่แถบเมนู ส่วนบน Windows อยู่ที่มุมขวาของแถบงาน สีของแผงจะเปลี่ยนตามแมวที่คุณเลือก

<table>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/th-actions.jpg" width="410" alt="ลองท่าทาง"><br><b>ลองท่าทาง</b><br>คลิกเพื่อดูแต่ละท่า ปรับขนาด และเปิดหรือปิดเอฟเฟกต์</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/th-shape.jpg" width="410" alt="รูปร่าง"><br><b>รูปร่าง</b><br>รูปร่างสำเร็จ 4 แบบ และการตั้งค่าให้เป็นแบบของคุณ 11 อย่าง</td>
</tr>
<tr>
<td align="center" width="50%"><img src="docs/images/readme/panel/th-coat.jpg" width="410" alt="สีขน"><br><b>สีขน</b><br>เปลี่ยนสี วาดลาย ส่งออกเป็นไฟล์</td>
<td align="center" width="50%"><img src="docs/images/readme/panel/th-new.jpg" width="410" alt="เพิ่มแมว"><br><b>เพิ่มแมว</b><br>เลือกสีขนและตั้งชื่อ หรือนำเข้าแมวที่คนอื่นส่งมา</td>
</tr>
</table>

## ติดตั้งบน Mac

ต้องใช้ macOS 14 ขึ้นไป fork นี้ยังไม่มีไฟล์สำเร็จรูปให้ดาวน์โหลด กรุณาสร้างแอปเอง ใช้เวลาประมาณหนึ่งนาที ต้องมี Xcode หรือ Command Line Tools (`xcode-select --install`)

```bash
# ในโฟลเดอร์ของ repo นี้
scripts/build.sh
open "dist/Meow Cursor.app"
```

`scripts/build.sh` จะสร้างแอปแบบ universal (Apple Silicon + Intel) และทิ้งไฟล์ zip สำหรับแชร์ไว้ใน `dist/` ถ้าต้องการสร้างเฉพาะสถาปัตยกรรมของ Mac ตัวเอง ให้ตั้ง `MEOW_NATIVE=1` ถ้าจะเก็บแอปไว้ ให้ลาก `dist/Meow Cursor.app` ไปที่โฟลเดอร์ “แอปพลิเคชัน” ถ้า macOS บล็อกครั้งแรกเพราะแอปไม่ได้ผ่านการรับรอง ให้ไปที่ “การตั้งค่าระบบ → ความเป็นส่วนตัวและความปลอดภัย” เลื่อนลง แล้วคลิก “ยืนยันจะเปิด” ทำแค่ครั้งเดียว

เมื่อเปิดครั้งแรก ตัวชี้จะกลายเป็นแมวชิบิสีดำล้วน และแอปจะให้คุณเลือกแมวตัวแรก ถ้าจะหยุดพัก เปลี่ยนแมว หรือออก ให้คลิกหน้าแมวบนแถบเมนู เมื่อออกแล้ว ตัวชี้ปกติจะกลับมา

หลังจากนั้นแมวจะมาเองทุกครั้งที่เข้าสู่ระบบ ถ้าไม่ต้องการ ให้คลิกหน้าแมวบนแถบเมนู แล้วเอาเครื่องหมายหน้า “เปิดอัตโนมัติ” ออก หรือปิดที่มุมขวาล่างของหน้า “ลองท่าทาง”

## ติดตั้งบน Windows

ต้องใช้ Windows 11 แบบ 64 บิต ไม่ต้องติดตั้งอย่างอื่นเพิ่ม Windows 10 ก็น่าจะใช้ได้ แต่ยังไม่มีใครลอง

1. ดาวน์โหลด `Meow-Cursor-…-Windows-x64.zip` จาก [Releases ของต้นฉบับ](https://github.com/ang09356684/meow-cursor/releases) (เวอร์ชัน Windows เป็นแบบต้นฉบับ fork นี้ไม่ได้แก้) คลิกขวาที่ไฟล์ แล้วเลือก “แยกทั้งหมด”
2. เปิดโฟลเดอร์ที่แยกไฟล์แล้ว ดับเบิลคลิก `MeowCursor.exe`
3. แอปนี้ไม่มีลายเซ็นดิจิทัล ครั้งแรก Windows จึงจะแสดงคำเตือน ถ้าเป็นหน้าต่าง “Windows protected your PC” ให้คลิก “ข้อมูลเพิ่มเติม” (More info) แล้วคลิก “เรียกใช้ต่อไป” (Run anyway) ถ้าบอกว่าตรวจสอบผู้เผยแพร่ไม่ได้ ให้คลิก “เรียกใช้” (Run)

เมื่อเปิดครั้งแรก ตัวชี้จะกลายเป็นแมวสามสี และแอปจะให้คุณเลือกแมวตัวแรก

| สิ่งที่อยากทำ | วิธีทำ |
|---|---|
| เปลี่ยนแมว สี หรือขนาด | คลิกหน้าแมวที่มุมขวาของแถบงาน ถ้าไม่เห็น ให้คลิก “^” ข้าง ๆ ก่อน |
| หยุดพักหรือออก | คลิกขวาที่หน้าแมว |
| ไม่ให้เปิดเองเมื่อเข้าสู่ระบบ | คลิกขวาที่หน้าแมว แล้วเอาเครื่องหมายหน้า “เปิดอัตโนมัติ” ออก หรือปิดที่มุมขวาล่างของหน้า “ลองท่าทาง” |
| ตัวชี้หายไป | กด Ctrl+Alt+Shift+M เพื่อปิดแอป แล้วตัวชี้ปกติจะกลับมา |
| อัปเดต | ออกจากแอปก่อน แล้วเอาโฟลเดอร์ใหม่แทนที่โฟลเดอร์เดิม แมวและการตั้งค่ายังอยู่ครบ |
| ลบออก | เอาเครื่องหมายหน้า “เปิดอัตโนมัติ” ออกแล้วปิดแอป จากนั้นลบโฟลเดอร์ แมวและการตั้งค่าอยู่ใน `%APPDATA%\MeowCursor` |

ระหว่างที่ Windows ถามว่าจะอนุญาตให้เปลี่ยนแปลงหรือไม่ หรือระหว่างที่เมนูเริ่มเปิดอยู่ จะเห็นตัวชี้ปกติ พอปิดแล้วแมวจะกลับมา

จะสร้างแอปเองก็ได้ ต้องมี [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)

```powershell
# ในโฟลเดอร์ของ repo นี้ ไฟล์ zip จะอยู่ใน windows\dist
powershell -ExecutionPolicy Bypass -File windows\package.ps1
```

## แชร์แมวของคุณ

1. ในหน้า “สีขน” คลิก “ส่งออก…” แมวจะถูกบันทึกเป็นไฟล์ `.meowcat` ขนาดแค่ไม่กี่ KB
2. ส่งไฟล์ให้เพื่อน เพื่อนลากไฟล์เข้าแผงควบคุมก็จะได้แมวแบบเดียวกัน บน Mac ดับเบิลคลิกไฟล์ก็ได้ แชร์กันระหว่าง Mac กับ Windows ได้

ในไฟล์มีแค่ชื่อ สี ลาย และรูปร่างของแมว ไม่มีรูปถ่าย

## สร้างแมวของคุณจากรูปถ่าย

เครื่องมือจะลอกลายจากรูปถ่ายออกมาเป็นแบบร่าง จากนั้นค่อยแก้โดยเทียบกับรูปจนเหมือน

ต้องมีรูปจากสี่มุมนี้ มุมละ 2–3 รูป ซ้ายและขวาหมายถึงซ้ายขวาของแมว ลายสองข้างมักไม่เหมือนกัน

| มุม | วิธีถ่าย |
|---|---|
| หน้าตรง | ย่อตัวให้เท่าความสูงของแมว ให้หน้าแมวหันเข้ากล้อง ตาลืมอยู่ |
| ด้านซ้ายทั้งตัว | หัวแมวหันไปทางซ้ายของรูป ยืนหรือเดินอยู่ |
| ด้านขวาทั้งตัว | หัวแมวหันไปทางขวาของรูป ยืนหรือเดินอยู่ |
| ด้านหลังจากมุมสูง | แมวหันหลังให้ ถ่ายจากด้านบนลงมา ให้เห็นตั้งแต่หูทั้งสองข้างจนถึงหลัง มุมนี้คนลืมบ่อยที่สุด ถ้าไม่มี ลายตรงท้ายทอยจะผิด |

วิธีที่ง่ายที่สุดคือเปิด [Claude Code](https://claude.com/claude-code) ในโฟลเดอร์นี้ แล้วบอกว่า “เพิ่มแมวตัวใหม่จากรูปในโฟลเดอร์นี้” สกิล `new-cat` ที่ให้มาด้วยจะตรวจรูป ทำแบบร่าง แก้ไข แล้วให้คุณยืนยัน

ตัวเครื่องมือเองประมวลผลรูปบน Mac ของคุณเท่านั้น แต่ถ้าใช้ Claude Code นั้น Claude ต้องดูรูป รูปจึงจะถูกส่งไปให้ Claude

จะรันคำสั่งเองก็ได้

```bash
swift build -c release
.build/release/CatCursor --new-cat mimi --name มีมี่ --photos ~/Pictures/mimi --out preview/mimi
# เทียบกับรูปใน preview/mimi/mimi-check/ แก้ preview/mimi/mimi.json แล้วส่งออก
.build/release/CatCursor --cats preview/mimi --export-cats ~/Desktop
```

ดับเบิลคลิก `มีมี่.meowcat` บนเดสก์ท็อปเพื่อเพิ่มเข้าแอป คู่มือฉบับเต็มอยู่ที่ [docs/03_new_cat.md](docs/03_new_cat.md) (ภาษาจีน)

## การพัฒนา

เวอร์ชัน Mac เขียนด้วย Swift กับ AppKit, SwiftUI และ Metal โดยไม่ใช้แพ็กเกจภายนอก เวอร์ชัน Windows อยู่ใน `windows/` เขียนด้วย C# กับ WPF และ Direct3D แมวไม่ใช่ชุดรูปภาพ แต่วาดสดจากโครงกระดูกและเชดเดอร์ จึงหันได้ทุกทิศทาง

![โครงกระดูก](docs/images/skeleton.png)

เอกสารเป็นภาษาจีนตัวเต็ม

| หัวข้อ | ไฟล์ |
|---|---|
| ภาพรวมและรายการเอกสาร | [docs/01_flow.md](docs/01_flow.md) |
| สถาปัตยกรรมและพิกัดของลาย | [docs/02_architecture.md](docs/02_architecture.md) |
| โครงกระดูกและท่าทาง | [docs/04_rig.md](docs/04_rig.md), [docs/07_motion.md](docs/07_motion.md) |
| การแปลและการเพิ่มภาษา | [docs/10_languages.md](docs/10_languages.md) |
| เวอร์ชัน Windows | [docs/09_mac_windows.md](docs/09_mac_windows.md) |

```bash
scripts/check.sh       # ตรวจท่าทางและการวาดภาพ (chibi std max min)
scripts/check/panel.sh     # ตรวจแผงควบคุม
scripts/readme.sh          # สร้างรูปในหน้านี้ใหม่ (ต้องมี ffmpeg)
```

## ที่มา

ได้แรงบันดาลใจจาก [Cat cursor](https://x.com/bitan_builds/status/2136065279038029899) ของ Bitan Paul ([@bitan_builds](https://x.com/bitan_builds)) ส่วนตัวแมวและโปรแกรมสร้างขึ้นใหม่ทั้งหมด

## สัญญาอนุญาต

[MIT](LICENSE) ใช้ แก้ไข และเผยแพร่ได้อย่างอิสระ เพียงคงข้อความสัญญาอนุญาตไว้
