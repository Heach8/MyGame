# Dokular

Hepsi [Poly Haven](https://polyhaven.com) dokularıdır, lisans CC0 (kamu malı, ticari kullanım serbest).
Renk dokusu griye çevrilip ortalaması 0.5 olacak şekilde düzenlendi (renk oyunda verilir, doku yalnız ayrıntı katar), 512 piksele küçültüldü.
`_n` ile biten dosyalar OpenGL normal haritasıdır (nor_gl).

| Dosya | Poly Haven adı |
|---|---|
| cimen | sparse_grass |
| kum | coast_sand_01 |
| tas_yol | cobblestone_floor_01 |
| kar | snow_02 |
| siva | white_plaster_02 |
| kiremit | clay_roof_tiles |
| tahta | wood_planks |
| kabuk | bark_brown_02 |
| kumas | hessian_230 |
| kadife | velour_velvet |
| parke | laminate_floor_02 |
| mermer | marble_01 |
| tugla | red_brick_03 |
| mese | oak_veneer_01 |

`_a` ile biten dosyalar `StandardMaterial3D` için açık tonlu ayrıntıdır (doğrusal ortalama ~0.88): malzemenin rengi (`albedo_color`) korunur, doku yalnız damar/desen katar. `Visuals.textured()` kullanır.
