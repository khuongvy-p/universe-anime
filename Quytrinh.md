# Lộ Trình & Bộ Prompt Hoàn Chỉnh: Game Hành Động Đa Vũ Trụ Anime (Godot 4 + Antigravity IDE)

> **Phong cách game:** Góc nhìn 2.5D Top-Down Beat 'em up kiểu *Otherworld Legends* kết hợp nhịp chiến đấu tốc độ cao, hiệu ứng mãn nhãn kiểu *Jump Force MUGEN (hệ JUS)*.
> **Công cụ sử dụng:** Godot 4 + Godot MCP, Antigravity IDE (Gemini Pro), Fighter Factory Studio (tài nguyên MUGEN `.def`, `.sff`, `.snd`, `.air`, `.cns`, `.cmd`), Script JS trích xuất asset.

---

## Mục Lục
1. [Giai đoạn 0: Chuẩn bị môi trường & Quy tắc vàng](#giai-đoạn-0-chuẩn-bị-môi-trường--quy-tắc-vàng)
2. [Giai đoạn 1: Dựng Lõi Chiến Đấu & Bản Demo Luffy (Prompt 1 – 4)](#giai-đoạn-1-dựng-lõi-chiến-đấu--bản-demo-luffy-prompt-1--4)
3. [Giai đoạn 2: Kiến trúc Đa Vũ Trụ, Dungeon & Sảnh (Prompt 5 – 7)](#giai-đoạn-2-kiến-trúc-đa-vũ-trụ-dungeon--sảnh-prompt-5--7)
4. [Giai đoạn 3: Boss 2 Phase, Cốt Truyện, Boss Rush & Assist (Prompt 8 – 11)](#giai-đoạn-3-boss-2-phase-cốt-truyện-boss-rush--assist-prompt-8--11)
5. [Giai đoạn 4: Tự động nạp thêm 3 Vũ trụ Anime mới (Prompt 12 – 14)](#giai-đoạn-4-tự-động-nạp-thêm-3-vũ-trụ-anime-mới-prompt-12--14)
6. [Giai đoạn 5: Tối ưu, Cân bằng & Xuất bản Game (Prompt 15 – 16)](#giai-đoạn-5-tối-ưu-cân-bằng--xuất-bản-game-prompt-15--16)
7. [Checklist Kiểm Tra Lỗi Thường Gặp](#checklist-kiểm-tra-lỗi-thường-gặp)

---

## Giai đoạn 0: Chuẩn bị môi trường & Quy tắc vàng

Trước khi chạy các Prompt bên dưới trong Antigravity IDE, hãy đảm bảo:
1. **Kết nối Godot MCP** đã hoạt động ổn định trong Antigravity IDE.
2. **Cài đặt hiển thị Pixel Art (Godot 4):** Vào `Project Settings > Rendering > Textures > Canvas Textures > Default Texture Filter` chọn **Nearest** để sprite MUGEN không bị mờ.
3. **File `.gdignore`:** Nếu copy thư mục MUGEN gốc (`.sff`, `.snd`) vào trong project Godot, **bắt buộc** tạo 1 file rỗng tên `.gdignore` bên trong thư mục đó để Godot không tự động import gây đơ máy.
4. **Quy tắc chạy Prompt:** Chạy lần lượt từng Prompt -> bấm **F5 (Play)** trong Godot để kiểm tra -> sửa lỗi (nếu có) rồi mới sang Prompt tiếp theo.

---

## Giai đoạn 1: Dựng Lõi Chiến Đấu & Bản Demo Luffy (Prompt 1 – 4)

### Prompt 1: Dựng lõi hiệu ứng chiến đấu (`CombatJuice`, Camera & VFX)
```text
Kết nối Godot MCP và tạo hệ thống hiệu ứng chiến đấu dùng chung cho dự án Godot 4 (2.5D Top-Down pixel art):
1. Tạo Autoload `CombatJuice.gd` (đặt Process Mode = Always) gồm các hàm:
   - `hitstop(duration)`: khựng khung hình khi đánh trúng.
   - `camera_shake(intensity, duration)`: rung màn hình theo lực đánh.
   - `spawn_afterimage(sprite_node, tint_color)`: tạo bóng mờ tàn ảnh khi lướt.
   - `trigger_vanish_flash(duration)`: bật shader trắng-đen/đảo màu toàn màn hình + hiện dấu `!` đỏ + `Engine.time_scale = 0.05` rồi trả về `1.0`.
   - `trigger_super_cutin(portrait_texture, duration)`: bật lớp phủ tối nền trên CanvasLayer, tạm dừng game (`get_tree().paused = true`) ngoại trừ node nhân vật tung chiêu và UI, chạy AnimationPlayer trượt ảnh chân dung nhân vật ngang màn hình trong `duration` giây rồi tự trả `paused = false`.
   - `trigger_ko_finish()`: chớp màn hình đỏ + hiện chữ K.O. phong cách mực tàu + giảm `Engine.time_scale = 0.2` trong 1.2 giây rồi trả về `1.0`.
2. Tạo Scene `BattleCamera.tscn` (`Camera2D`) tự nhận lệnh rung và zoom nhẹ vào nhân vật khi tung chiêu cuối.
3. Tạo Scene `VFXEffect.tscn` dùng `AnimatedSprite2D` gắn sẵn `CanvasItemMaterial` với `blend_mode = BLEND_MODE_ADD` để nền đen tự trong suốt và phát sáng rực rỡ, tự hủy (`queue_free()`) sau khi chạy hết animation.
```

### Prompt 2: Nạp asset Luffy & dựng khung nhân vật 2.5D giả lập trục Z
```text
Đọc file JSON/JS mapping asset Luffy của tôi trong `res://assets/characters/luffy/` và thực hiện qua Godot MCP:
1. Tạo resource `SpriteFrames` (`.tres`) cho Luffy từ các sprite đã xuất (giữ đúng tốc độ frame theo dữ liệu, đặt `centered = true`, bộ lọc Nearest, căn chân nhân vật về điểm dưới cùng).
2. Tạo Scene `BaseCharacter.tscn` theo cấu trúc chuẩn 2.5D Beat 'em up:
   - `CharacterRoot` (`CharacterBody2D`): xử lý di chuyển 8 hướng X/Y trên mặt sàn và va chạm tường.
   - `GroundShadow` (`Sprite2D`): bóng tròn tối bán trong suốt bám sát đất.
   - `VisualPivot` (`Node2D`): dịch chuyển theo độ cao giả lập `visual_pivot.position.y = -z_height` với trọng lực trục Z (`z_velocity`, `z_gravity`).
   - Bên trong `VisualPivot`: `AnimatedSprite2D`, `AuraSprite` (gắn `CanvasItemMaterial` chế độ `BLEND_MODE_ADD`), `Hitbox` và `Hurtbox` (`Area2D`).
3. Quy tắc va chạm: đòn đánh chỉ trúng khi `Hitbox` chạm `Hurtbox` VÀ khoảng cách mặt đất `abs(attacker.global_position.y - target.global_position.y) < 35` VÀ độ lệch độ cao `abs(attacker.z_height - target.z_height) < 50`.
```

### Prompt 3: Code bộ chiêu thức demo cho Luffy
```text
Tạo `LuffyPlayer.tscn` kế thừa từ `BaseCharacter.tscn` và viết State Machine (`Idle`, `Move`, `Dash`, `Combo1`, `Combo2`, `Combo3`, `AirLauncher`, `AirCombo`, `Ultimate`, `Hurt`, `Dead`) có hỗ trợ Input Buffering (0.15s) để nối combo mượt:
- `WASD`: di chuyển 8 hướng, tự lật mặt trái/phải.
- `Space` / `Shift`: lướt nhanh (Dash) tạo 4 bóng tàn ảnh qua `CombatJuice.spawn_afterimage()`. Nếu bấm đúng lúc sắp trúng đòn (Perfect Dodge) thì kích hoạt `trigger_vanish_flash()` và dịch chuyển ra sau lưng kẻ địch.
- `J`: chuỗi đánh thường 3 đòn có nối combo, mỗi đòn trúng gọi `hitstop(0.05)` + rung nhẹ + phát âm thanh đánh từ thư mục sound của Luffy.
- `K`: đòn hất tung (gán `z_velocity = 420` cho mục tiêu) rồi tự động bật nhảy theo để đánh combo trên không.
- `U`: chiêu Ultimate gọi `trigger_super_cutin()`, tối màn hình, spawn VFX từ `VFXEffect.tscn` (`BLEND_MODE_ADD`) và gây sát thương nhiều hit liên tục kèm rung camera mạnh.
```

### Prompt 4: Dựng Đấu trường Demo, Kẻ địch thử nghiệm & Bộ đếm Combo
```text
Tạo Scene chính `DemoArena.tscn`:
1. Tạo mặt sàn đấu 2.5D có tường giới hạn 4 cạnh, bật `Y Sort Enabled = true` trên node chứa nhân vật và kẻ địch để nhân vật đứng trước/sau nhau đúng chiều sâu như *Otherworld Legends*.
2. Tạo `TrainingBoss.tscn` kế thừa từ `BaseCharacter.tscn`, có thanh máu, biết bị hất tung theo trục Z, văng lùi (knockback), và cứ mỗi 3 giây sẽ nháy đỏ cảnh báo rồi tung 1 đòn đánh thường để test tính năng né phản đòn (`Z-Vanish`).
3. Tạo HUD hiển thị thanh máu Player, thanh năng lượng Ultimate, thanh máu Boss, và **Combo Counter** tự nhảy số lớn khi đánh liên hoàn (reset sau 2 giây không đánh trúng). Khi máu Boss về 0, gọi `CombatJuice.trigger_ko_finish()`.
```

---

## Giai đoạn 2: Kiến trúc Đa Vũ Trụ, Dungeon & Sảnh (Prompt 5 – 7)

### Prompt 5: Tách dữ liệu nhân vật (Data-Driven Architecture)
```text
Refactor `LuffyPlayer.tscn` thành hệ thống hướng dữ liệu (Data-Driven) để sau này thêm nhân vật từ nhiều vũ trụ anime không cần code lại:
1. Tạo Resource script `CharacterData.gd` (kế thừa `Resource`) chứa: `character_name`, `universe_id`, `max_hp`, `move_speed`, `base_damage`, `sprite_frames`, `cutin_portrait`, `skill_vfx_scene`, `assist_character_data`, và `sound_bank` (Dictionary âm thanh).
2. Chuyển toàn bộ thông số của Luffy hiện tại vào file `res://data/characters/luffy_g5.tres`.
3. Tạo Autoload `GameManager.gd` lưu `selected_universe`, `selected_character_data`, danh sách các buff/Quả cầu linh hồn người chơi đang mang trong lượt chơi (run), và hàm áp dụng buff lên nhân vật.
```

### Prompt 6: Vòng lặp Dungeon, Quái nhỏ, Rương & Quả cầu Linh hồn
```text
Xây dựng vòng lặp chiến đấu kiểu *Otherworld Legends* gồm chuỗi phòng nối tiếp:
1. Tạo `EnemyMob.tscn` (kế thừa `BaseCharacter.tscn`, AI cơ bản: đuổi theo người chơi, căn chỉnh trục Y ngang bằng người chơi rồi nháy đỏ đánh).
2. Tạo `DungeonRoom.tscn` có `WaveManager`: khi người chơi bước vào phòng sẽ khóa Cổng Vũ Trụ, sinh 2 đợt quái nhỏ (3–5 con/đợt). Khi diệt hết quái, mở khóa cổng và spawn 1 `RewardChest.tscn` ở giữa phòng.
3. Tạo hệ thống **Quả cầu Linh hồn (Soul Orbs)**: tạo Resource `SoulOrbData.gd` và 6 nâng cấp mẫu:
   - +25% sát thương đòn đánh.
   - +30% tốc độ hồi năng lượng Ultimate.
   - Đòn `Combo3` tạo sóng xung kích tầm xa.
   - `Dash` để lại vụ nổ sét gây sát thương.
   - Hồi 30% máu tối đa.
   - Tăng 20% tốc độ đánh và di chuyển.
   Khi chạm vào rương, hiện UI `SoulOrbPickerUI` cho chọn 1 trong 3 quả cầu ngẫu nhiên, cộng thẳng hiệu ứng vào `GameManager` và nhân vật.
4. Kết nối luồng màn chơi: Phòng Quái 1 -> Rương -> Cổng -> Phòng Quái 2 -> Rương -> Cổng -> Phòng Boss cuối.
```

### Prompt 7: Sảnh Đa Vũ Trụ (Multiverse Hub)
```text
Tạo Scene khởi đầu `MultiverseHub.tscn` làm sảnh trung tâm trước khi vào trận:
1. Thiết kế sảnh có khu vực chọn Vũ Trụ (One Piece, Solo Leveling, Naruto, Shadow Garden và dễ mở rộng thêm) cùng 1 **Cổng Chiến Đấu (Battle Portal)** ở phía trên cùng.
2. Khi người chơi đi tới bục/khu vực vũ trụ và bấm `E`, mở giao diện chọn Vũ trụ và chọn Nhân vật thuộc vũ trụ đó (cho phép đổi qua lại liên tục ngay tại sảnh; đổi nhân vật xong lập tức cập nhật `CharacterData` của nhân vật đang điều khiển).
3. Khi đi vào Cổng Chiến Đấu, chuyển cảnh vào `DungeonRoom.tscn` với nhân vật vừa chọn.
4. Đặt sẵn 1 cổng phụ **Boss Rush (Đấu riêng Boss)** ở góc phải sảnh để kết nối ở giai đoạn tiếp theo.
```

---

## Giai đoạn 3: Boss 2 Phase, Cốt Truyện, Boss Rush & Assist (Prompt 8 – 11)

### Prompt 8: Nâng cấp Boss Đa Vũ Trụ (Thanh Giáp, 2 Phase & Boss Ultimate)
```text
Nâng cấp `TrainingBoss.tscn` thành `MultiverseBoss.tscn` (nhận dữ liệu từ bất kỳ `CharacterData.tres` nào) với cơ chế chiến đấu kịch tính:
1. **Thanh Giáp (Stagger / Super Armor Bar):** Thêm thanh giáp màu vàng ngay dưới thanh máu Boss. Khi giáp > 0, Boss vẫn nhận sát thương nhưng không bị gián đoạn chiêu và không bị hất tung. Khi đánh vỡ giáp về 0, gọi `CombatJuice.hitstop(0.12)` + hiệu ứng vỡ giáp, Boss bị choáng 3 giây (lúc này hất tung `K` và nối combo trên không bình thường), sau đó hồi đầy giáp.
2. **AI thông minh theo khoảng cách:** Gần (< 90px) dùng combo 3 đòn; trung bình (90–220px) dùng Dash áp sát; xa (> 220px) dùng chiêu tầm xa hoặc dịch chuyển (`Z-Vanish`) ra sau lưng người chơi khi bị đánh quá 10 hit liên tiếp.
3. **Phase 2 (Máu <= 50%):** Boss bật bất tử 1.5s, đẩy lùi người chơi, bật `AuraSprite` đậm màu hơn, tăng 20% tốc độ đánh và mở khóa chiêu **Boss Ultimate**: hiện vùng cảnh báo đỏ trên mặt sàn -> gọi `CombatJuice.trigger_super_cutin()` bằng ảnh chân dung của Boss -> tung chiêu diện rộng (người chơi có thể bấm `Space`/`Shift` đúng lúc để `Z-Vanish` né đòn).
```

### Prompt 9: Cốt truyện Đa Vũ Trụ & Màn Chào Sân Boss (Dialogue + Boss Intro)
```text
Tạo hệ thống cốt truyện và hội thoại đa vũ trụ:
1. Tạo Resource `StoryDialogueData.gd` chứa danh sách câu thoại (`speaker_name`, `universe_tag`, `portrait_texture`, `side` trái/phải, `text_line`) và tạo 2 kịch bản mẫu khi 2 nhân vật từ 2 vũ trụ khác nhau chạm trán.
2. Tạo Scene `DialogueUI.tscn` (`CanvasLayer`): hiển thị 2 ảnh nhân vật hai bên (người đang nói sáng lên, người còn lại tối nhẹ), hộp thoại chạy chữ từng ký tự, bấm `Space` để qua câu và nút `ESC` để bỏ qua nhanh (`Skip`).
3. Tạo hiệu ứng **Boss Intro**: khi bước vào Phòng Boss, khóa điều khiển -> `BattleCamera` lia sang Boss -> chạy hội thoại đối đầu -> hiện banner chéo giữa màn hình ghi tên Boss và tên Vũ trụ trong 1.2s kèm âm thanh trống/kiếm -> trả camera về trung tâm và bắt đầu trận đấu.
```

### Prompt 10: Chế độ Đấu Riêng Boss (Boss Rush) & Triệu hồi Đồng đội (Assist)
```text
Bổ sung 2 tính năng chiến đấu nâng cao:
1. **Chế độ Đấu riêng Boss (`BossRushUI.tscn`):** Kết nối vào cổng phụ ở `MultiverseHub.tscn`. Khi tương tác, hiện danh sách tất cả Boss đã có `.tres`, cho phép chọn độ khó:
   - **Luyện tập:** Người chơi bất tử để tập né `Z-Vanish` và tập nối combo.
   - **Thường:** Chỉ số chuẩn.
   - **Ác mộng:** Boss đánh nhanh hơn 30%, giáp dày hơn.
   Sau khi hạ Boss, hiện bảng tổng kết thời gian, chuỗi Combo cao nhất, số lần né hoàn hảo và chấm hạng `S / A / B / C`.
2. **Kỹ năng Triệu hồi Hỗ trợ (phím `L` — Assist):** Tạo `AssistSummon.tscn` (không nhận sát thương, tự hủy sau 1 chiêu). Khi bấm `L` (hồi chiêu 12s), triệu hồi nhân vật trong `assist_character_data` nhảy ra cạnh người chơi, tung 1 đòn đánh có `VFXEffect` hỗ trợ giữ combo trên không rồi biến mất kèm hiệu ứng chớp/khói.
```

### Prompt 11: Hệ thống Âm thanh theo Vũ trụ & Lưu tiến độ
```text
Hoàn thiện vòng đời game bằng 2 Autoload:
1. **`AudioManager.gd`:** Quản lý nhạc nền (`BGM`) và hiệu ứng (`SFX`) theo từng kênh bus riêng (`Master`, `BGM`, `SFX`, `Voice`). Tự động chuyển nhạc mượt (fade out/in 0.8s) theo trạng thái: Sảnh Đa Vũ Trụ -> Phòng Quái -> Phòng Boss Phase 1 -> Phòng Boss Phase 2 (dồn dập hơn).
2. **`SaveManager.gd`:** Lưu/đọc file `user://save_data.json` gồm: nhân vật & vũ trụ đang chọn, danh sách Boss đã hạ gục, hạng cao nhất của từng Boss trong Boss Rush, và tổng điểm Tinh Hoa Linh Hồn (dùng để nâng chỉ số vĩnh viễn tại Sảnh sau mỗi lần chơi).
```

---

## Giai đoạn 4: Tự động nạp thêm 3 Vũ trụ Anime mới (Prompt 12 – 14)

### Prompt 12: Nâng cấp script JS & trích xuất hàng loạt Boruto, Gojo Satoru, Yuno
```text
Hãy kiểm tra lại script JS trích xuất asset Luffy mà tôi đã viết trong dự án, sau đó nâng cấp nó thành một script dùng chung (`tools/extract_mugen_batch.js`) nhận đầu vào là đường dẫn thư mục MUGEN + tên nhân vật đầu ra.

Tiếp theo, chạy script để quét file `.def`, `.cmd`, `.cns`, `.air`, `.sff`, `.snd` và xuất sprite (PNG chuẩn hóa trục tâm chân + xóa nền), VFX, ảnh Cut-in, âm thanh (WAV) và file `anim_map.json` cho 3 nhân vật sau:
1. **Boruto** (Anime Boruto): `F:\DulieucanhanOD\new game to make by unreal 5\Boruto\Boruto` -> xuất vào `res://assets/characters/boruto/`
2. **Gojo Satoru** (Anime Jujutsu Kaisen): `F:\DulieucanhanOD\new game to make by unreal 5\TC_Gojo_Satoru` -> xuất vào `res://assets/characters/gojo_satoru/`
3. **Yuno Royal Knight** (Anime Black Clover): `F:\DulieucanhanOD\new game to make by unreal 5\Yuno_Royal_Knight` -> xuất vào `res://assets/characters/yuno_royal_knight/`

Với mỗi nhân vật, chỉ trích xuất các animation cốt lõi (Idle, Run, Dash/Teleport, Combo 1–3, AirLauncher, AirCombo, 1–2 Skill đặc trưng, 1 Ultimate, Hurt, Knockdown, VFX đòn đánh và ảnh Cut-in) để giữ dự án nhẹ. Không đọc toàn bộ file `.cns`/`.air` vào chat, hãy xử lý bằng script và in ra bảng báo cáo ngắn gọn (số frame, số file âm thanh, lỗi palette nếu có) sau khi chạy xong.
```

### Prompt 13: Đóng gói `SpriteFrames`, VFX đặc trưng & `CharacterData.tres`
```text
Dựa trên kết quả `anim_map.json` và tài nguyên vừa xuất trong `res://assets/characters/` của **Boruto**, **Gojo Satoru**, và **Yuno Royal Knight**, hãy dùng Godot MCP thực hiện:
1. Tạo 3 file `SpriteFrames` (`.tres`) tương ứng với bộ lọc `Nearest` và đúng tốc độ FPS theo thời gian tick của MUGEN (`60 ticks = 1 giây`).
2. Tạo Scene VFX riêng cho từng nhân vật (kế thừa `VFXEffect.tscn`, bật `CanvasItemMaterial` chế độ `BLEND_MODE_ADD`):
   - **Boruto:** hiệu ứng Rasengan / tia sét Karma.
   - **Gojo Satoru:** hiệu ứng Lục Nhãn, Xích (Red) / Thương (Blue) / Tử (Hollow Purple) và nền tối Lãnh Địa (`Infinite Void`) đặt trên `CanvasLayer` có `layer = -1` khi dùng Ultimate để không che mất nhân vật và HUD.
   - **Yuno Royal Knight:** hiệu ứng gió xanh lục, Spirit Dive và vệt chém gió tầm xa.
3. Tạo 3 file `CharacterData.tres` trong `res://data/characters/`:
   - `boruto.tres` (tốc độ đánh nhanh, combo linh hoạt).
   - `gojo_satoru.tres` (tầm đánh rộng, sát thương kỹ năng cao, khung thời gian né `Z-Vanish` rộng hơn giả lập Vô Hạn).
   - `yuno_royal_knight.tres` (thiên về đánh tầm trung/xa và combo trên không mạnh).
```

### Prompt 14: Mở rộng Sảnh Đa Vũ Trụ, Pool Boss & Cốt truyện đối đầu
```text
Cập nhật hệ thống Đa Vũ Trụ trong Godot qua MCP để tích hợp thêm 3 anime mới:
1. Mở rộng `UniverseEnum` / `GameManager.gd` hỗ trợ đầy đủ các vũ trụ hiện có, bổ sung: **Boruto**, **Jujutsu Kaisen (JJK)**, và **Black Clover**.
2. Cập nhật `MultiverseHub.tscn`: nâng cấp menu chọn Vũ trụ dạng danh sách cuộn/lưới để có thể chuyển qua lại nhanh giữa tất cả các vũ trụ và chọn nhân vật (**Luffy**, **Boruto**, **Gojo Satoru**, **Yuno Royal Knight**) ngay tại sảnh.
3. Đưa `boruto.tres`, `gojo_satoru.tres`, và `yuno_royal_knight.tres` vào danh sách **Boss ngẫu nhiên cuối Dungeon** (luôn ưu tiên chọn Boss khác vũ trụ với nhân vật người chơi đang cầm) và thêm vào danh sách của `BossRushUI.tscn`.
4. Tạo thêm 3 kịch bản `StoryDialogueData.tres` ngắn cho màn Boss Intro (Luffy gặp Gojo Satoru, Gojo gặp Yuno, Boruto gặp Luffy) kèm Banner tên Boss + tên Vũ trụ khi vào trận.
```

---

## Giai đoạn 5: Tối ưu, Cân bằng & Xuất bản Game (Prompt 15 – 16)

### Prompt 15: Menu Chính, Cài đặt (Settings), Tạm dừng & Tối ưu hiệu năng
```text
Hoàn thiện giao diện người dùng và tối ưu hiệu năng cho bản phát hành:
1. Tạo `MainMenu.tscn` (nút Chơi mới / Tiếp tục, Cài đặt, Thoát) với nền động và đặt làm Main Scene của dự án.
2. Tạo `PauseMenu.tscn` (bấm `ESC` trong trận): Tiếp tục, Cài đặt âm lượng (`Master`, `BGM`, `SFX`, `Voice`), Chế độ toàn màn hình (`Fullscreen`/`Windowed`), Về Sảnh Đa Vũ Trụ.
3. Tối ưu hiệu năng (Object Pooling nhẹ & Dọn rác): đảm bảo mọi `VFXEffect`, `Afterimage`, và `FloatingDamageNumber` đều tự `queue_free()` sạch sẽ, không rò rỉ bộ nhớ khi đánh combo 50+ hit.
4. Thêm hiển thị số sát thương bay lên (`DamageNumber.tscn` màu trắng cho đòn thường, màu vàng lớn cho chí mạng/phá giáp).
```

### Prompt 16: Kiểm tra toàn diện & Chuẩn bị Xuất bản (.exe)
```text
Hãy kiểm tra toàn bộ dự án Godot qua MCP để chuẩn bị xuất bản file chạy Windows (`.exe`):
1. Rà soát toàn bộ các file `.gd` và `.tscn` xem có đường dẫn tài nguyên nào bị gãy (broken reference), thiếu tín hiệu (signal) hoặc lỗi cảnh báo đỏ trong Output không.
2. Kiểm tra lại `Project Settings`:
   - Window Stretch Mode = `canvas_items`, Aspect = `keep` (hỗ trợ mọi màn hình 16:9 không bị méo pixel).
   - Xác nhận thư mục chứa file MUGEN thô (nếu nằm trong project) không bị đóng gói vào file `.pck` khi Export.
3. Liệt kê hướng dẫn từng bước ngắn gọn để tôi cấu hình Export Preset (Windows Desktop) và build ra file `.exe` chạy độc lập.
```

---

## Checklist Kiểm Tra Lỗi Thường Gặp

* **Sprite bị trượt chân khi đánh:** Kiểm tra lại cặp tọa độ `Axis (X, Y)` trong file `.sff`/`.air` ở script JS; đảm bảo mọi frame của nhân vật được căn cùng tâm chân (bottom-center).
* **VFX có khung vuông đen:** Kiểm tra node `VFXEffect` đã gắn `CanvasItemMaterial` với `Blend Mode = Add` chưa.
* **Ảnh nhân vật mới bị sai màu (tím/xanh):** File `.sff` thuộc chuẩn SFFv1 dùng bảng màu rời (`.act`). Yêu cầu Antigravity đọc thêm file `.act` khai báo trong `.def` rồi chạy lại script JS cho riêng nhân vật đó.
* **Kẹt màn hình sau khi dùng Ultimate:** Kiểm tra `CombatJuice` và node chạy Cut-in đã đặt `Process Mode = Always` chưa để vẫn chạy được khi `get_tree().paused = true`.
* **Godot Editor không hiện thay đổi sau khi MCP sửa file:** Tắt các tab Scene đang mở trong Godot Editor trước khi cho Antigravity sửa hàng loạt file `.tscn`, hoặc chuyển cửa sổ sang Godot để Editor tự reload.