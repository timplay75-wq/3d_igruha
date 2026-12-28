class_name MarksmanVisual
extends ArcherVisual
## Сильный лучник: тело и лук как у лучника, но с золотом. Линий прицела у веера три, у тяжёлой стрелы одна толстая.

func _skin_mat() -> ShaderMaterial: return Fx.mat(SH_BODY, {rim_color = Color(0.95, 0.80, 0.50), rim = 0.34, lift = 1.45, dissolve_color = Color(1.0, 0.78, 0.4), energy = 0.8})
