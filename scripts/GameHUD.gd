class_name GameHUD
extends CanvasLayer
## Боевой HUD (CanvasLayer): строится полностью в коде, без дочерних узлов в .tscn.
##
## Сверху: Дерево / Лом / Шестерёнки, фаза дня-ночи + волна, таймер фазы, HP Костра.
## Снизу слева: виртуальный джойстик (мышь и касание) — эмулирует ui_left/right/up/down.
## Снизу справа: кнопка гранаты (видна, если has_grenade_module) и кнопка рекламы.
## Снизу по центру: компактная панель оружия героя (1 Пистолет / 2 Дробовик / 3 Автомат)
## и кнопка «Герой [B]» — окно прокачки героя за дерево/лом (действует до конца забега).
##
## Зависимости: автолоады GameManager и DayNightManager; игрок в группе "player"
## (Player.gd добавляет себя в группу), костёр в группе "campfire" (Campfire.gd).

const PLAYER_GROUP: String = "player"
const CAMPFIRE_GROUP: String = "campfire"

## Джойстик: размер базы (230x230 на сенсорных экранах — удобно для пальца),
## радиус ручки 50 px, мёртвая зона (доля радиуса), отступ от края.
const JOY_SIZE: float = 230.0
const JOY_KNOB_RADIUS: float = 50.0
const JOY_DEADZONE: float = 0.15
const EDGE_MARGIN: float = 24.0
## Отступ базы джойстика от левого и нижнего края экрана (px): стик сдвинут
## дальше от самого угла, чтобы большому пальцу было удобно его удерживать.
const JOY_OFFSET_LEFT: float = 52.0
const JOY_OFFSET_BOTTOM: float = 52.0
## Плавающий стик: доли ширины (x) и высоты (y) экрана, задающие левую нижнюю
## зону — касание в любой её точке переносит центр джойстика под палец игрока.
const JOY_FLOAT_ZONE_MAX_X: float = 0.45
const JOY_FLOAT_ZONE_MIN_Y: float = 0.35
## Время плавного переноса базы джойстика под палец, сек.
const JOY_FLOAT_MOVE_TIME: float = 0.08
## Размер кнопок действий: увеличены на ~36% по ширине и высоте от 150x48,
## чтобы по ним было легко попадать пальцем на телефоне (204x66).
const BUTTON_SIZE: Vector2 = Vector2(204.0, 66.0)
## Шрифт кнопок действий (крупный, 18 px — читается на телефоне).
const BUTTON_FONT_SIZE: int = 18
## Полоса прогресса перезарядки гранаты внутри кнопки (px от краёв кнопки).
const GRENADE_BAR_HEIGHT: float = 6.0
const GRENADE_BAR_MARGIN_H: float = 8.0
const GRENADE_BAR_MARGIN_BOTTOM: float = 4.0
const GRENADE_BAR_BG_COLOR: Color = Color(0.05, 0.06, 0.08, 0.95)
const GRENADE_BAR_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.85)
## Заливка полосы: янтарная во время перезарядки, зелёная — когда граната готова.
const GRENADE_BAR_CHARGING_COLOR: Color = Color(0.95, 0.62, 0.18, 1.0)
const GRENADE_BAR_READY_COLOR: Color = Color(0.35, 0.85, 0.45, 1.0)

## Награда за рекламу: дерево масштабируется от текущей волны (25 + 5 * current_wave),
## лом — фиксированный бонус.
const SUPPLY_AD_WOOD_BASE: int = 25
const SUPPLY_AD_WOOD_PER_WAVE: int = 5
const SUPPLY_AD_SCRAP: int = 15
## Перезарядка кнопки рекламы припасов, сек.
const SUPPLY_AD_COOLDOWN: float = 60.0
## Текст кнопки рекламы: обычный и с обратным отсчётом перезарядки.
const AD_BUTTON_TEXT: String = "Припасы (Реклама)"
const AD_BUTTON_COOLDOWN_TEXT: String = "Припасы (%dс)"

const PHASE_COLOR_DAY: Color = Color(1.0, 0.92, 0.55)
const PHASE_COLOR_DUSK: Color = Color(1.0, 0.6, 0.3)
const PHASE_COLOR_NIGHT: Color = Color(1.0, 0.4, 0.4)
const TEXT_COLOR: Color = Color(1.0, 1.0, 1.0)
const WOOD_TEXT_COLOR: Color = Color(0.85, 0.6, 0.35)
const SCRAP_TEXT_COLOR: Color = Color(0.75, 0.8, 0.85)
const GEARS_TEXT_COLOR: Color = Color(1.0, 0.85, 0.35)

## Оформление HUD: тёмно-графитовая палитра с оранжевым акцентом.
const TOP_BAR_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.92)
const TOP_BAR_BORDER_COLOR: Color = Color(0.26, 0.28, 0.33, 0.95)
const TOP_BAR_PADDING: Vector2 = Vector2(16.0, 8.0)
const ACCENT_COLOR: Color = Color(0.902, 0.494, 0.133) # #e67e22
const BUTTON_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.96)
const BUTTON_HOVER_BG_COLOR: Color = Color(0.20, 0.22, 0.27, 0.98)
const BUTTON_PRESSED_BG_COLOR: Color = Color(0.08, 0.09, 0.12, 0.98)
const BUTTON_DISABLED_BG_COLOR: Color = Color(0.14, 0.14, 0.16, 0.85)
const BUTTON_DISABLED_BORDER_COLOR: Color = Color(0.35, 0.36, 0.40, 1.0)
const BUTTON_TEXT_COLOR: Color = Color(1.0, 0.92, 0.78)
## Мини-иконки ресурсов рядом со счётчиками (фиксированный квадрат 20x20).
const ICON_SIZE: float = 20.0
const WOOD_ICON: Texture2D = preload("res://assets/sprites/wood_icon.png")
const SCRAP_ICON: Texture2D = preload("res://assets/sprites/scrap_icon.png")
const GEAR_ICON: Texture2D = preload("res://assets/sprites/gear_icon.png")
## Компактная кнопка рекламы: меньше стандартной (~25%), с собственными отступами.
const AD_BUTTON_SIZE: Vector2 = Vector2(147.0, 36.0)
const AD_BUTTON_FONT_SIZE: int = 13
const AD_BUTTON_MARGIN_H: float = 8.0
const AD_BUTTON_MARGIN_V: float = 4.0
## Кнопка паузы «||» в правом верхнем углу: размер, шрифт, отступы и StyleBoxFlat.
const TOP_RIGHT_BUTTON_SIZE: Vector2 = Vector2(38.0, 28.0)
const TOP_RIGHT_BUTTON_FONT_SIZE: int = 16
const TOP_RIGHT_BUTTON_MARGIN_H: float = 6.0
const TOP_RIGHT_BUTTON_MARGIN_V: float = 2.0
const TOP_RIGHT_BUTTON_GAP: int = 6
## Дополнительный отступ блока TopRightButtons от правого края экрана (px),
## чтобы кнопка паузы «||» не прижималась к самой границе и не обрезалась.
const TOP_RIGHT_EXTRA_MARGIN: float = 12.0
const PAUSE_BUTTON_TEXT: String = "||"
const PAUSE_BUTTON_SIZE: Vector2 = TOP_RIGHT_BUTTON_SIZE
const PAUSE_BUTTON_FONT_SIZE: int = TOP_RIGHT_BUTTON_FONT_SIZE
const PAUSE_BUTTON_MARGIN_H: float = TOP_RIGHT_BUTTON_MARGIN_H
const PAUSE_BUTTON_MARGIN_V: float = TOP_RIGHT_BUTTON_MARGIN_V
## Окно паузы (StyleBoxFlat): затемнение, панель и 3 кнопки.
const PAUSE_MENU_TITLE: String = "ПАУЗА"
const PAUSE_MENU_DIM_COLOR: Color = Color(0.02, 0.03, 0.05, 0.72)
const PAUSE_MENU_PANEL_BG_COLOR: Color = Color(0.11, 0.12, 0.15, 0.98)
const PAUSE_MENU_PANEL_BORDER_COLOR: Color = Color(0.26, 0.28, 0.33, 1.0)
const PAUSE_MENU_PANEL_PADDING: float = 22.0
const PAUSE_MENU_TITLE_FONT_SIZE: int = 28
const PAUSE_MENU_TITLE_COLOR: Color = Color(1.0, 0.85, 0.45)
const PAUSE_MENU_BUTTON_SIZE: Vector2 = Vector2(280.0, 50.0)
const PAUSE_MENU_BUTTON_FONT_SIZE: int = 18
const PAUSE_MENU_CONTINUE_TEXT: String = "Продолжить"
const PAUSE_MENU_RESTART_TEXT: String = "Перезапустить"
const PAUSE_MENU_MAIN_MENU_TEXT: String = "В главное меню"
## Строка громкости в окне паузы: подпись, ползунок 0..1, шаг и значение по умолчанию.
const PAUSE_MENU_VOLUME_LABEL_TEXT: String = "Громкость:"
const PAUSE_MENU_VOLUME_MIN: float = 0.0
const PAUSE_MENU_VOLUME_MAX: float = 1.0
const PAUSE_MENU_VOLUME_STEP: float = 0.05
const PAUSE_MENU_VOLUME_DEFAULT: float = 1.0
const PAUSE_MENU_VOLUME_SLIDER_WIDTH: float = 180.0
## Ниже этого значения ползунка шина Master глушится (тишина).
const PAUSE_MENU_VOLUME_MUTE_THRESHOLD: float = 0.01
## Кнопка рывка (мобильная): подпись, текст перезарядки, размер и шрифт.
## Размер увеличен минимум на 35% (было 150x40) с крупным шрифтом 18 px.
const DASH_BUTTON_TEXT: String = "Рывок [Shift]"
const DASH_BUTTON_COOLDOWN_TEXT: String = "Рывок: %.1fс"
const DASH_BUTTON_SIZE: Vector2 = Vector2(204.0, 66.0)
const DASH_BUTTON_FONT_SIZE: int = 18

## Панель оружия героя внизу по центру: компактные кнопки 1/2/3 + «Герой [B]».
const WEAPON_BUTTON_HEIGHT: float = 34.0
const WEAPON_BUTTON_FONT_SIZE: int = 13
const WEAPON_BUTTON_MARGIN_H: float = 8.0
const WEAPON_BUTTON_MARGIN_V: float = 4.0
const WEAPON_BUTTON_GAP: int = 6
## Нижний отступ панели оружия (под ней остаётся место до края экрана).
const WEAPON_BAR_BOTTOM_MARGIN: float = 18.0
## Полуширина полосы панели: кнопки центрируются внутри неё.
const WEAPON_BAR_HALF_WIDTH: float = 300.0
## Цвета подписей кнопок оружия: активное — золотое, купленное — обычное,
## недоступное по цене — приглушённо-красное.
const WEAPON_COLOR_ACTIVE: Color = Color(1.0, 0.85, 0.35)
const WEAPON_COLOR_OWNED: Color = Color(1.0, 0.92, 0.78)
const WEAPON_COLOR_UNAFFORDABLE: Color = Color(0.72, 0.50, 0.46)
## Подписи окна прокачки героя.
const HERO_BUTTON_TEXT: String = "Герой [B]"
const HERO_PANEL_TITLE: String = "ГЕРОЙ"
const HERO_PANEL_HINT: String = "Улучшения и оружие действуют до конца забега."
const HERO_PANEL_WEAPONS_HINT: String = "Оружие: 1 — Пистолет, 2 — Дробовик (25 дер./15 лом), 3 — Автомат (35 дер./30 лом)."
const HERO_PANEL_CLOSE_TEXT: String = "Закрыть"
const HERO_PANEL_WIDTH: float = 560.0
const HERO_ROW_FONT_SIZE: int = 15
const HERO_LEVEL_LABEL_WIDTH: float = 74.0
const HERO_BUY_BUTTON_SIZE: Vector2 = Vector2(140.0, 32.0)
const HERO_BUY_BUTTON_FONT_SIZE: int = 13
const HERO_HINT_FONT_SIZE: int = 12
const HERO_HINT_COLOR: Color = Color(0.70, 0.73, 0.78)
## Кириллическая клавиша И (русская раскладка) для окна «Герой» (латинская B — KEY_B).
const RU_KEY_I_UPPER: int = 0x418
const RU_KEY_I_LOWER: int = 0x438
## Полоса здоровья Костра: ярко-оранжевая заливка с тёмной окантовкой.
const HP_BAR_BG_COLOR: Color = Color(0.08, 0.09, 0.11, 0.95)
const HP_BAR_BORDER_COLOR: Color = Color(0.0, 0.0, 0.0, 0.9)
const HP_BAR_FILL_COLOR: Color = Color(1.0, 0.52, 0.12, 1.0)
const HP_BAR_FILL_BORDER_COLOR: Color = Color(0.45, 0.18, 0.03, 1.0)
## Компактная кнопка досрочного старта волны (видна только в фазе DAY).
const START_WAVE_BUTTON_TEXT: String = "Начать волну"
const START_WAVE_BUTTON_SIZE: Vector2 = Vector2(132.0, 26.0)
const START_WAVE_BUTTON_FONT_SIZE: int = 12
const START_WAVE_BUTTON_MARGIN_H: float = 8.0
const START_WAVE_BUTTON_MARGIN_V: float = 3.0
## Награда шестерёнками за досрочный старт волны (вызов skip_to_night из DAY).
const EARLY_WAVE_GEAR_REWARD: int = 2
## Группы дневных событий (LootCrate / RescuableSurvivor) для стрелок-указателей.
const LOOT_CRATE_GROUP: String = "loot_crate"
const RESCUABLE_SURVIVOR_GROUP: String = "rescuable_survivor"
## Стрелки-указатели на объекты за пределами экрана (рисуются на Control-слое).
const INDICATOR_EDGE_MARGIN: float = 28.0
const INDICATOR_ARROW_LENGTH: float = 14.0
const INDICATOR_ARROW_HALF_WIDTH: float = 6.0
## Золотисто-жёлтая стрелка — сундук (LootCrate), ярко-зелёная — выживший (RescuableSurvivor).
const INDICATOR_LOOT_CRATE_COLOR: Color = Color(1.0, 0.80, 0.15, 0.95)
const INDICATOR_LOOT_CRATE_OUTLINE_COLOR: Color = Color(0.35, 0.20, 0.0, 0.9)
const INDICATOR_SURVIVOR_COLOR: Color = Color(0.30, 1.0, 0.35, 0.95)
const INDICATOR_SURVIVOR_OUTLINE_COLOR: Color = Color(0.02, 0.26, 0.05, 0.9)
const INDICATOR_OUTLINE_WIDTH: float = 1.5
## Мини-туториал первого дня: пунктирная стрелка от игрока к цели на земле.
const TUTORIAL_WOOD_NODE_GROUP: String = "wood_node"
const TUTORIAL_STORAGE_GROUP: String = "storage"
const TUTORIAL_BUILD_ZONE_GROUP: String = "build_zone"
const TUTORIAL_MACHINEGUN_NAME: String = "machinegun"
## Сколько дерева на складе нужно, чтобы вести игрока к зоне пулемёта.
const TUTORIAL_WOOD_NEEDED: int = 20
## Геометрия пунктира: длина штриха, промежуток, толщина линии и наконечник, px.
const TUTORIAL_DASH_LENGTH: float = 10.0
const TUTORIAL_DASH_GAP: float = 8.0
const TUTORIAL_LINE_WIDTH: float = 3.0
const TUTORIAL_ARROW_LENGTH: float = 16.0
const TUTORIAL_ARROW_HALF_WIDTH: float = 8.0
## Отступ начала линии от игрока и конца наконечника от цели, px.
const TUTORIAL_START_OFFSET: float = 16.0
const TUTORIAL_TARGET_GAP: float = 2.0
## Скорость бега штрихов (px/с) и пульсации прозрачности (рад/с).
const TUTORIAL_DASH_FLOW_SPEED: float = 46.0
const TUTORIAL_PULSE_SPEED: float = 5.0
const TUTORIAL_MIN_ALPHA: float = 0.45
const TUTORIAL_MAX_ALPHA: float = 0.95
const TUTORIAL_LINE_COLOR: Color = Color(1.0, 0.86, 0.3, 1.0)
const TUTORIAL_OUTLINE_COLOR: Color = Color(0.35, 0.2, 0.0, 0.9)
## Предупреждение о боссе-громиле: крупная красная плашка по центру на 3 сек.
const WAVE_SPAWNER_GROUP: String = "wave_spawner"
const BOSS_WARNING_TEXT: String = "ОСТОРОЖНО: ГРОМИЛА!"
const BOSS_WARNING_FONT_SIZE: int = 40
const BOSS_WARNING_HOLD_TIME: float = 3.0
const BOSS_WARNING_FADE_IN: float = 0.15
const BOSS_WARNING_FADE_OUT: float = 0.35
const BOSS_WARNING_BG_COLOR: Color = Color(0.52, 0.05, 0.05, 0.94)
const BOSS_WARNING_BORDER_COLOR: Color = Color(1.0, 0.25, 0.2, 1.0)
const BOSS_WARNING_TEXT_COLOR: Color = Color(1.0, 0.92, 0.85)
## Фиолетовая плашка предупреждения о Некроманте (заменяет Громилу с 10-й волны).
const NECROMANCER_WARNING_TEXT: String = "ОСТОРОЖНО: НЕКРОМАНТ!"
const NECROMANCER_WARNING_BG_COLOR: Color = Color(0.24, 0.08, 0.38, 0.94)
const NECROMANCER_WARNING_BORDER_COLOR: Color = Color(0.80, 0.50, 1.0, 1.0)
const NECROMANCER_WARNING_TEXT_COLOR: Color = Color(0.97, 0.90, 1.0)
## Золотая плашка «Идеальная оборона»: ночь прошла без единого урона по Костру.
const PERFECT_DEFENSE_TEXT_FORMAT: String = "ИДЕАЛЬНАЯ ОБОРОНА! +%d шест."
const PERFECT_DEFENSE_FONT_SIZE: int = 30
const PERFECT_DEFENSE_HOLD_TIME: float = 2.6
const PERFECT_DEFENSE_FADE_IN: float = 0.15
const PERFECT_DEFENSE_FADE_OUT: float = 0.35
const PERFECT_DEFENSE_BG_COLOR: Color = Color(0.30, 0.22, 0.04, 0.95)
const PERFECT_DEFENSE_BORDER_COLOR: Color = Color(1.0, 0.85, 0.30, 1.0)
const PERFECT_DEFENSE_TEXT_COLOR: Color = Color(1.0, 0.95, 0.72)
## Смещение плашки вверх от центра экрана (на 80 px выше прежней позиции,
## чтобы не накладывалась на плашку «Волна зачищена!»).
const PERFECT_DEFENSE_TOP_OFFSET: float = -232.0
## Задержка показа после сигнала perfect_defense (сек), чтобы плашки не совпадали.
const PERFECT_DEFENSE_SHOW_DELAY: float = 1.3

## --- Погода (Пакет 4): «Ночной дождь» и «Утренний туман» ---------------------
## Ночной дождь: косые полупрозрачные капли (CPUParticles2D с градиентной
## текстурой-каплей) + лёгкое приглушённое синее затемнение экрана.
const WEATHER_RAIN_COLOR: Color = Color(0.62, 0.74, 0.95, 0.55)
const WEATHER_RAIN_TINT_COLOR: Color = Color(0.10, 0.16, 0.36, 0.16)
## Направление полёта капель (косой дождь влево-вниз).
const WEATHER_RAIN_DIRECTION: Vector2 = Vector2(-0.35, 1.0)
const WEATHER_RAIN_AMOUNT: int = 90
const WEATHER_RAIN_LIFETIME: float = 1.4
const WEATHER_RAIN_PREPROCESS: float = 1.0
const WEATHER_RAIN_SPEED_MIN: float = 340.0
const WEATHER_RAIN_SPEED_MAX: float = 430.0
const WEATHER_RAIN_SPREAD_DEG: float = 6.0
const WEATHER_RAIN_GRAVITY: Vector2 = Vector2(-90.0, 380.0)
const WEATHER_RAIN_SPAWN_ABOVE: float = 24.0
const WEATHER_RAIN_SCALE_MIN: float = 0.7
const WEATHER_RAIN_SCALE_MAX: float = 1.15
const WEATHER_RAIN_DROP_WIDTH: int = 3
const WEATHER_RAIN_DROP_HEIGHT: int = 14
## Утренний туман: мягкая светлая виньетка у краёв + 4 полупрозрачные полосы
## (верх/низ/лево/право), которые медленно плывут и «дышат» по прозрачности.
const WEATHER_FOG_COLOR: Color = Color(0.82, 0.86, 0.88, 1.0)
const WEATHER_FOG_EDGE_MAX_ALPHA: float = 0.46
const WEATHER_FOG_BAND_ALPHA: float = 0.36
const WEATHER_FOG_BAND_OVERSCAN: float = 48.0
const WEATHER_FOG_DRIFT_SPEED: float = 0.7
const WEATHER_FOG_BREATHE_SPEED: float = 1.1
const WEATHER_FOG_DRIFT_AMPLITUDE: float = 34.0
const WEATHER_FOG_TEXTURE_SIZE: int = 128
## Плавное появление/исчезновение погоды при смене суток, сек.
const WEATHER_FADE_TIME: float = 1.2

## Ночной счётчик врагов (под верхней панелью, виден только в фазе NIGHT).
const ENEMIES_GROUP: String = "enemies"
const NIGHT_COUNTER_FORMAT: String = "НОЧЬ · Врагов: %d"
const NIGHT_COUNTER_FONT_SIZE: int = 18
const NIGHT_COUNTER_TOP_OFFSET: float = 62.0
const NIGHT_COUNTER_HEIGHT: float = 26.0
const NIGHT_COUNTER_HALF_WIDTH: float = 140.0
const NIGHT_COUNTER_COLOR: Color = Color(1.0, 0.55, 0.5)
## Красная рамка у края экрана: плавная вспышка при получении Костром урона
## с мягким затуханием за DAMAGE_EDGE_FADE_OUT секунд (1.2 с).
const DAMAGE_EDGE_FADE_IN: float = 0.08
const DAMAGE_EDGE_FADE_OUT: float = 1.2
const DAMAGE_EDGE_MAX_ALPHA: float = 0.85
const DAMAGE_EDGE_COLOR: Color = Color(1.0, 0.10, 0.08, 1.0)
## Плашка ночного модификатора: показывается на 3.5 сек в начале ночи (с 3-й волны).
const MODIFIER_BANNER_HOLD_TIME: float = 3.5
const MODIFIER_BANNER_FADE_IN: float = 0.15
const MODIFIER_BANNER_FADE_OUT: float = 0.35
const MODIFIER_BANNER_TITLE_FONT_SIZE: int = 28
const MODIFIER_BANNER_DESC_FONT_SIZE: int = 15
const MODIFIER_BANNER_BG_COLOR: Color = Color(0.14, 0.08, 0.22, 0.94)
const MODIFIER_BANNER_BORDER_COLOR: Color = Color(0.72, 0.45, 1.0, 1.0)
const MODIFIER_BANNER_TITLE_COLOR: Color = Color(0.95, 0.88, 1.0)
const MODIFIER_BANNER_DESC_COLOR: Color = Color(0.85, 0.82, 0.92)
## Смещение плашки модификатора вверх от центра экрана, чтобы не перекрывать
## плашку босса (она ровно в центре).
const MODIFIER_BANNER_TOP_OFFSET: float = -150.0

const MOVE_ACTIONS: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]

## Виньетка низкого HP Костра: порог доли HP, скорость пульсации, прозрачность.
const LOW_HP_VIGNETTE_THRESHOLD: float = 0.25
const LOW_HP_VIGNETTE_PULSE_SPEED: float = 4.5
const LOW_HP_VIGNETTE_MIN_ALPHA: float = 0.18
const LOW_HP_VIGNETTE_MAX_ALPHA: float = 0.55
const LOW_HP_VIGNETTE_COLOR: Color = Color(0.85, 0.05, 0.05, 1.0)
const LOW_HP_VIGNETTE_TEXTURE_SIZE: int = 128
## Подсказка «Форсаж Костра»: дистанция до костра, кнопка и её отступ снизу.
const FUEL_HINT_RADIUS: float = 110.0
const FUEL_BUTTON_TEXT: String = "Подбросить дрова (15 Дер.)"
## Текст кнопки на сенсорных устройствах: без клавиши [E], т.к. клавиатуры нет.
const FUEL_BUTTON_TEXT_TOUCH: String = "Подбросить дрова (15 Дер.)"
const FUEL_BUTTON_SIZE: Vector2 = Vector2(260.0, 44.0)
const FUEL_BUTTON_FONT_SIZE: int = 14
const FUEL_BUTTON_BOTTOM_MARGIN: float = 96.0
## Плашка «Волна зачищена!» по центру экрана.
const WAVE_CLEARED_TEXT: String = "Волна зачищена!"
const WAVE_CLEARED_FONT_SIZE: int = 34
const WAVE_CLEARED_HOLD_TIME: float = 1.1
const WAVE_CLEARED_FADE_IN: float = 0.1
const WAVE_CLEARED_FADE_OUT: float = 0.3
const WAVE_CLEARED_BG_COLOR: Color = Color(0.10, 0.26, 0.12, 0.92)
const WAVE_CLEARED_BORDER_COLOR: Color = Color(0.45, 1.0, 0.55, 1.0)
const WAVE_CLEARED_TEXT_COLOR: Color = Color(0.92, 1.0, 0.85)

## Надпись «Возрождение через: X.Xс» по центру экрана во время смерти игрока.
const RESPAWN_FONT_SIZE: int = 44
const RESPAWN_TEXT_COLOR: Color = Color(1.0, 0.35, 0.3)
const RESPAWN_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.95)
const RESPAWN_OUTLINE_SIZE: int = 8
const RESPAWN_TEXT_FORMAT: String = "Возрождение через: %.1fс"

## Нажатие кнопки рекламы. Если к сигналу подключён SDK-обработчик, он сам показывает
## рекламу и после успеха вызывает grant_supply_reward(). Без обработчика награда
## выдаётся сразу (удобно для разработки в редакторе).
signal supply_ad_requested

var _joy_base: Control = null
var _joy_vector: Vector2 = Vector2.ZERO
var _joy_touch_index: int = -1
var _joy_mouse_active: bool = false
## Плавающий стик: касание началось в левой нижней зоне, центр джойстика
## перенесён под палец игрока (до отпускания).
var _joy_floating: bool = false
## Экранная точка, в которую перенесён центр базы при плавающем стике.
var _joy_float_center: Vector2 = Vector2.ZERO
## Твин плавного переноса базы джойстика под палец.
var _joy_reposition_tween: Tween = null

var _wood_label: Label = null
var _scrap_label: Label = null
var _gears_label: Label = null
var _phase_label: Label = null
var _timer_label: Label = null
var _hp_bar: ProgressBar = null
var _grenade_button: Button = null
var _dash_button: Button = null
var _dash_progress: ProgressBar = null
## Текущее визуальное состояние полосы рывка (true — рывок готов, зелёная заливка).
var _dash_ready_visual: bool = false
var _ad_button: Button = null
var _pause_button: Button = null
var _pause_menu: Control = null
var _pause_open: bool = false
var _start_wave_button: Button = null
var _respawn_label: Label = null
## Остаток перезарядки кнопки рекламы припасов, сек (0 — кнопка активна).
var _supply_ad_cooldown_left: float = 0.0
## Окно/вкладка потеряли фокус (звук и пауза удерживаются до возврата фокуса).
var _focus_lost: bool = false
## Пауза была поставлена именно из-за потери фокуса (снимаем только её).
var _auto_paused_by_focus: bool = false
## Полоса прогресса перезарядки гранаты внутри кнопки.
var _grenade_progress: ProgressBar = null
var _grenade_bar_fill_charging: StyleBoxFlat = null
var _grenade_bar_fill_ready: StyleBoxFlat = null
## Текущее визуальное состояние полосы (true — граната готова, зелёная заливка).
var _grenade_ready_visual: bool = false
## Игрок, к сигналам которого мы подключились (для показа отсчёта возрождения).
var _bound_player: Player = null

var _campfire_bound: bool = false
## Слой отрисовки стрелок-указателей и текущие позиции/направления стрелок.
var _indicator_layer: Control = null
var _indicator_positions: Array[Vector2] = []
var _indicator_directions: Array[Vector2] = []
## Цвета заливки/обводки стрелок (параллельно позициям и направлениям).
var _indicator_fill_colors: Array[Color] = []
var _indicator_outline_colors: Array[Color] = []
## Слой и состояние мини-туториала 1-го дня.
var _tutorial_layer: Control = null
var _tutorial_enabled: bool = true
var _tutorial_has_target: bool = false
var _tutorial_time: float = 0.0
var _tutorial_start_screen: Vector2 = Vector2.ZERO
var _tutorial_end_screen: Vector2 = Vector2.ZERO
## Плашка предупреждения о боссе и привязка к WaveSpawner.
var _boss_banner: PanelContainer = null
var _boss_banner_tween: Tween = null
var _wave_spawner_bound: bool = false
## Виньетка низкого HP Костра (< 25%): слой, фаза пульсации, доля HP и флаг разрушения.
var _vignette: TextureRect = null
var _vignette_time: float = 0.0
var _campfire_hp_ratio: float = 1.0
var _campfire_destroyed: bool = false
## Подсказка «Форсаж Костра» и привязанный Костёр.
var _fuel_button: Button = null
var _bound_campfire: Campfire = null
## Плашка «Волна зачищена!» по центру экрана.
var _wave_cleared_banner: PanelContainer = null
var _wave_cleared_tween: Tween = null
## Ночной счётчик врагов под верхней панелью.
var _night_counter_label: Label = null
## Красная рамка-вспышка у края экрана при получении Костром урона.
var _danger_edge: TextureRect = null
var _danger_edge_tween: Tween = null

## Погода (Пакет 4): слой-контейнер, группы дождя и тумана, анимация тумана.
var _weather_layer: Control = null
var _rain_group: Control = null
var _rain_tint: ColorRect = null
var _rain_particles: CPUParticles2D = null
var _fog_group: Control = null
var _fog_edge: TextureRect = null
var _fog_bands: Array[TextureRect] = []
var _weather_active: String = ""
var _weather_time: float = 0.0
var _weather_tweens: Dictionary = {}
## Плашка ночного модификатора (заголовок + описание) и её Tween.
var _modifier_banner: PanelContainer = null
var _modifier_banner_tween: Tween = null
var _modifier_banner_title: Label = null
var _modifier_banner_desc: Label = null
## Золотая плашка «Идеальная оборона» и её Tween.
var _perfect_banner: PanelContainer = null
var _perfect_banner_tween: Tween = null
## Стиль и подпись плашки босса (перекрашиваются под Некроманта / Громилу).
var _boss_banner_style: StyleBoxFlat = null
var _boss_banner_label: Label = null
## Панель оружия внизу по центру: контейнер, кнопки оружия (в порядке WEAPON_IDS)
## и кнопка «Герой [B]».
var _weapon_bar: HBoxContainer = null
var _weapon_buttons: Array[Button] = []
var _hero_button: Button = null
## Окно прокачки героя (открывается кнопкой «Герой [B]» или клавишей B/И).
var _hero_panel: Control = null
var _hero_panel_open: bool = false
## Строки окна героя: {"id": String, "level": Label, "buy": Button}.
var _hero_rows: Array[Dictionary] = []


func _ready() -> void:
	# HUD работает и во время паузы, чтобы корректно отпускать джойстик.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	# Слой погоды строится самым первым — он рисуется над миром, но позади
	# всех элементов интерфейса (и позади виньетки/рамки урона).
	_build_weather_layer()
	# Виньетка строится первой — она рисуется позади остальных элементов HUD.
	_build_low_hp_vignette()
	_build_danger_edge()
	_build_top_bar()
	_build_night_counter()
	_build_joystick()
	_build_action_buttons()
	_build_weapon_bar()
	_build_hero_panel()
	_build_fuel_button()
	_build_respawn_label()
	_build_tutorial_layer()
	_build_offscreen_indicator_layer()
	_build_boss_banner()
	_build_wave_cleared_banner()
	_build_modifier_banner()
	_build_perfect_defense_banner()
	_build_pause_menu()

	GameManager.resources_changed.connect(_on_resources_changed)
	GameManager.gears_changed.connect(_on_gears_changed)
	DayNightManager.time_updated.connect(_on_time_updated)
	DayNightManager.day_started.connect(_on_phase_started)
	DayNightManager.dusk_started.connect(_on_phase_started)
	DayNightManager.night_started.connect(_on_phase_started)
	DayNightManager.wave_cleared.connect(_on_wave_cleared)
	if not DayNightManager.perfect_defense.is_connected(_on_perfect_defense):
		DayNightManager.perfect_defense.connect(_on_perfect_defense)
	if not DayNightManager.weather_changed.is_connected(_on_weather_changed):
		DayNightManager.weather_changed.connect(_on_weather_changed)
	if not YandexSDK.ad_finished.is_connected(_on_ad_finished):
		YandexSDK.ad_finished.connect(_on_ad_finished)

	_on_resources_changed(GameManager.wood, GameManager.scrap)
	_on_gears_changed(GameManager.gears)
	_on_time_updated(DayNightManager.time_left, DayNightManager.get_phase_name())
	_on_phase_started(DayNightManager.current_wave)
	# Начальная погода (могла быть выбрана до подключения HUD к сигналу).
	_apply_weather(DayNightManager.get_weather())
	_refresh_supply_ad_button(0.0)
	_refresh_weapon_buttons()


func _process(delta: float) -> void:
	_try_bind_player()
	_try_bind_wave_spawner()
	_refresh_respawn_label()
	# Перезарядка кнопки рекламы тикает всегда (даже на паузе меню/карточек).
	_refresh_supply_ad_button(delta)
	# Кнопки оружия показывают цену и доступность по текущим ресурсам.
	_refresh_weapon_buttons()
	# Открытое окно героя пересчитывает цену/доступность после каждой покупки.
	if _hero_panel_open:
		_refresh_hero_panel()
	# При паузе отпускаем действия джойстика, иначе персонаж поедет сам.
	if get_tree().paused:
		_reset_joystick()
		return
	_try_bind_campfire()
	_refresh_grenade_button()
	_refresh_dash_button()
	_refresh_fuel_button()
	_refresh_low_hp_vignette(delta)
	_refresh_night_counter()
	_refresh_offscreen_indicators()
	_refresh_tutorial(delta)
	_refresh_weather(delta)


# --- Реакция на потерю/возврат фокуса окна и вкладки ------------------------

## При сворачивании/переключении вкладки браузера глушим звук и ставим игру на паузу;
## при возврате фокуса снимаем паузу и возвращаем звук (с учётом ручного Mute игрока).
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_on_focus_lost()
		NOTIFICATION_WM_WINDOW_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_IN:
			_on_focus_gained()


func _on_focus_lost() -> void:
	if not is_node_ready() or _focus_lost:
		return
	_focus_lost = true
	# Во время рекламы паузу и звук уже удерживает YandexSDK (см. _on_ad_finished).
	if YandexSDK.is_ad_running():
		return
	SoundManager.set_focus_muted(true)
	if not get_tree().paused:
		_auto_paused_by_focus = true
		get_tree().paused = true
	_reset_joystick()


func _on_focus_gained() -> void:
	if not is_node_ready() or not _focus_lost:
		return
	_focus_lost = false
	# Если реклама ещё идёт, она сама снимет паузу и вернёт звук в _end_ad().
	if YandexSDK.is_ad_running():
		return
	SoundManager.set_focus_muted(false)
	if _auto_paused_by_focus:
		_auto_paused_by_focus = false
		if not _is_blocking_ui_open():
			get_tree().paused = false


## Реклама завершилась, пока окно было без фокуса: снова ставим паузу и глушим звук,
## чтобы игра не пошла в фоне; снимет их возврат фокуса.
func _on_ad_finished(_rewarded: bool) -> void:
	if not is_node_ready() or not _focus_lost:
		return
	if not get_tree().paused:
		_auto_paused_by_focus = true
		get_tree().paused = true
	SoundManager.set_focus_muted(true)


## Открыт ли экран, который сам удерживает паузу (меню, выбор карточек, поражение,
## окно прокачки героя).
func _is_blocking_ui_open() -> bool:
	if _pause_open or _hero_panel_open:
		return true
	return _is_external_blocking_ui_open()


# --- Построение интерфейса ------------------------------------------------

func _build_top_bar() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TopBarPanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = EDGE_MARGIN * 0.5
	panel.offset_right = -EDGE_MARGIN * 0.5
	panel.offset_top = EDGE_MARGIN * 0.5
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = TOP_BAR_BG_COLOR
	panel_style.border_color = TOP_BAR_BORDER_COLOR
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = TOP_BAR_PADDING.x
	panel_style.content_margin_right = TOP_BAR_PADDING.x
	panel_style.content_margin_top = TOP_BAR_PADDING.y
	panel_style.content_margin_bottom = TOP_BAR_PADDING.y
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bar)

	_wood_label = _make_label(WOOD_TEXT_COLOR)
	_scrap_label = _make_label(SCRAP_TEXT_COLOR)
	_gears_label = _make_label(GEARS_TEXT_COLOR)
	bar.add_child(_make_resource_group(WOOD_ICON, _wood_label))
	bar.add_child(_make_resource_group(SCRAP_ICON, _scrap_label))
	bar.add_child(_make_resource_group(GEAR_ICON, _gears_label))

	bar.add_child(_make_spacer())

	_phase_label = _make_label(TEXT_COLOR)
	_timer_label = _make_label(TEXT_COLOR)
	bar.add_child(_phase_label)
	bar.add_child(_timer_label)

	_start_wave_button = _make_button(START_WAVE_BUTTON_TEXT)
	_start_wave_button.custom_minimum_size = START_WAVE_BUTTON_SIZE
	_start_wave_button.add_theme_font_size_override("font_size", START_WAVE_BUTTON_FONT_SIZE)
	_start_wave_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_start_wave_button.visible = false
	_apply_hud_button_style(_start_wave_button, START_WAVE_BUTTON_MARGIN_H, START_WAVE_BUTTON_MARGIN_V)
	_start_wave_button.pressed.connect(_on_start_wave_pressed)
	bar.add_child(_start_wave_button)

	bar.add_child(_make_spacer())

	var hp_title: Label = _make_label(TEXT_COLOR)
	hp_title.text = "Костёр"
	bar.add_child(hp_title)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(180.0, 22.0)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = 1.0
	_hp_bar.value = 1.0
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.add_theme_stylebox_override("background", _make_hp_bar_background())
	_hp_bar.add_theme_stylebox_override("fill", _make_hp_bar_fill())
	bar.add_child(_hp_bar)

	# Блок в правом верхнем углу: только аккуратная кнопка паузы «||».
	var top_right: HBoxContainer = HBoxContainer.new()
	top_right.name = "TopRightButtons"
	top_right.add_theme_constant_override("separation", TOP_RIGHT_BUTTON_GAP)
	top_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(top_right)

	_pause_button = _make_top_right_button(PAUSE_BUTTON_TEXT, "PauseButton")
	_pause_button.pressed.connect(_on_pause_pressed)
	top_right.add_child(_pause_button)

	# Дополнительный правый отступ блока TopRightButtons от края экрана,
	# чтобы кнопка паузы «||» не прижималась к самой границе и не обрезалась.
	var top_right_margin: Control = Control.new()
	top_right_margin.name = "TopRightMargin"
	top_right_margin.custom_minimum_size = Vector2(TOP_RIGHT_EXTRA_MARGIN, 0.0)
	top_right_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(top_right_margin)


## Парная кнопка правого верхнего угла (звук / пауза): одинаковые размер, шрифт,
## отступы и общий StyleBoxFlat — кнопки визуально не отличаются по габаритам.
func _make_top_right_button(text: String, node_name: String) -> Button:
	var button: Button = _make_button(text)
	button.name = node_name
	button.custom_minimum_size = TOP_RIGHT_BUTTON_SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", TOP_RIGHT_BUTTON_FONT_SIZE)
	_apply_hud_button_style(button, TOP_RIGHT_BUTTON_MARGIN_H, TOP_RIGHT_BUTTON_MARGIN_V)
	return button


## Группа «иконка ресурса + счётчик» для верхней панели.
func _make_resource_group(icon_texture: Texture2D, label: Label) -> HBoxContainer:
	var group: HBoxContainer = HBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon: TextureRect = TextureRect.new()
	icon.texture = icon_texture
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(icon)
	group.add_child(label)
	return group


func _make_hp_bar_background() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = HP_BAR_BG_COLOR
	style.border_color = HP_BAR_BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style


func _make_hp_bar_fill() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = HP_BAR_FILL_COLOR
	style.border_color = HP_BAR_FILL_BORDER_COLOR
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _build_joystick() -> void:
	_joy_base = Control.new()
	_joy_base.name = "JoystickBase"
	_joy_base.anchor_left = 0.0
	_joy_base.anchor_top = 1.0
	_joy_base.anchor_right = 0.0
	_joy_base.anchor_bottom = 1.0
	_joy_base.offset_left = JOY_OFFSET_LEFT
	_joy_base.offset_right = JOY_OFFSET_LEFT + JOY_SIZE
	_joy_base.offset_top = -(JOY_OFFSET_BOTTOM + JOY_SIZE)
	_joy_base.offset_bottom = -JOY_OFFSET_BOTTOM
	_joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	_joy_base.focus_mode = Control.FOCUS_NONE
	_joy_base.gui_input.connect(_on_joystick_gui_input)
	_joy_base.draw.connect(_draw_joystick)
	add_child(_joy_base)
	# На ПК (нет тачскрина) джойстик скрыт, на мобильных/касаниях — виден.
	_joy_base.visible = DisplayServer.is_touchscreen_available()


func _build_action_buttons() -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -EDGE_MARGIN
	box.offset_bottom = -EDGE_MARGIN
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	_grenade_button = _make_button("Граната [ПКМ]")
	_grenade_button.visible = false
	_grenade_button.pressed.connect(_on_grenade_pressed)
	# Внутренние отступы поменьше, чтобы под текстом поместилась полоса перезарядки.
	_apply_hud_button_style(_grenade_button, GRENADE_BAR_MARGIN_H, 4.0)
	_grenade_progress = _make_grenade_progress_bar()
	_grenade_button.add_child(_grenade_progress)
	box.add_child(_grenade_button)

	# Компактная кнопка рывка (для мобильных устройств) рядом с гранатой.
	_dash_button = _make_button(DASH_BUTTON_TEXT)
	_dash_button.name = "DashButton"
	_dash_button.custom_minimum_size = DASH_BUTTON_SIZE
	_dash_button.add_theme_font_size_override("font_size", DASH_BUTTON_FONT_SIZE)
	_dash_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_hud_button_style(_dash_button, GRENADE_BAR_MARGIN_H, 4.0)
	_dash_progress = _make_grenade_progress_bar()
	_dash_progress.name = "CooldownBar"
	_dash_button.add_child(_dash_progress)
	_dash_button.pressed.connect(_on_dash_pressed)
	box.add_child(_dash_button)

	_ad_button = _make_button(AD_BUTTON_TEXT)
	_ad_button.custom_minimum_size = AD_BUTTON_SIZE
	_ad_button.add_theme_font_size_override("font_size", AD_BUTTON_FONT_SIZE)
	_apply_hud_button_style(_ad_button, AD_BUTTON_MARGIN_H, AD_BUTTON_MARGIN_V)
	_ad_button.pressed.connect(_on_ad_pressed)
	box.add_child(_ad_button)


## Компактная панель оружия героя внизу по центру: кнопки 1/2/3 и «Герой [B]».
## Кнопки показывают цену, пока оружие не куплено; покупка — по нажатию.
func _build_weapon_bar() -> void:
	if _weapon_bar != null:
		return
	_weapon_bar = HBoxContainer.new()
	_weapon_bar.name = "WeaponBar"
	_weapon_bar.anchor_left = 0.5
	_weapon_bar.anchor_right = 0.5
	_weapon_bar.anchor_top = 1.0
	_weapon_bar.anchor_bottom = 1.0
	_weapon_bar.offset_left = -WEAPON_BAR_HALF_WIDTH
	_weapon_bar.offset_right = WEAPON_BAR_HALF_WIDTH
	_weapon_bar.offset_top = -(WEAPON_BAR_BOTTOM_MARGIN + WEAPON_BUTTON_HEIGHT)
	_weapon_bar.offset_bottom = -WEAPON_BAR_BOTTOM_MARGIN
	_weapon_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapon_bar.add_theme_constant_override("separation", WEAPON_BUTTON_GAP)
	_weapon_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_weapon_bar)

	_weapon_buttons.clear()
	for i in GameManager.WEAPON_IDS.size():
		var weapon_id: String = GameManager.WEAPON_IDS[i]
		var button: Button = _make_weapon_bar_button("%d %s" % [i + 1, str(GameManager.WEAPON_TITLES.get(weapon_id, weapon_id))])
		button.name = "WeaponButton_%s" % weapon_id
		button.pressed.connect(_on_weapon_button_pressed.bind(weapon_id))
		_weapon_bar.add_child(button)
		_weapon_buttons.append(button)

	_hero_button = _make_weapon_bar_button(HERO_BUTTON_TEXT)
	_hero_button.name = "HeroButton"
	_hero_button.pressed.connect(_on_hero_button_pressed)
	_weapon_bar.add_child(_hero_button)


## Кнопка панели оружия: компактная, с собственным шрифтом и отступами.
func _make_weapon_bar_button(text: String) -> Button:
	var button: Button = _make_button(text)
	button.custom_minimum_size = Vector2(0.0, WEAPON_BUTTON_HEIGHT)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", WEAPON_BUTTON_FONT_SIZE)
	_apply_hud_button_style(button, WEAPON_BUTTON_MARGIN_H, WEAPON_BUTTON_MARGIN_V)
	return button


## Окно прокачки героя: затемнение, панель с 4 улучшениями (уровень + кнопка цены)
## и кнопка «Закрыть». Строится один раз, строки обновляются в _refresh_hero_panel().
func _build_hero_panel() -> void:
	if _hero_panel != null:
		return
	_hero_panel = Control.new()
	_hero_panel.name = "HeroPanel"
	_hero_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_hero_panel.visible = false
	add_child(_hero_panel)

	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.color = PAUSE_MENU_DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_panel.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_panel.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HeroPanelFrame"
	panel.add_theme_stylebox_override("panel", _make_pause_panel_style())
	center.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(HERO_PANEL_WIDTH, 0.0)
	panel.add_child(box)

	var title: Label = Label.new()
	title.text = HERO_PANEL_TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", PAUSE_MENU_TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", PAUSE_MENU_TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 5)
	box.add_child(title)

	box.add_child(_make_hero_hint_label(HERO_PANEL_HINT))

	_hero_rows.clear()
	for upgrade_id in GameManager.HERO_UPGRADE_IDS:
		box.add_child(_make_hero_upgrade_row(upgrade_id))

	box.add_child(_make_hero_hint_label(HERO_PANEL_WEAPONS_HINT))

	var close_button: Button = _make_pause_menu_button(HERO_PANEL_CLOSE_TEXT)
	close_button.pressed.connect(_close_hero_panel)
	box.add_child(close_button)


## Мелкая серая подсказка в окне героя (перенос по словам, по центру).
func _make_hero_hint_label(text: String) -> Label:
	var hint: Label = Label.new()
	hint.text = text
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", HERO_HINT_FONT_SIZE)
	hint.add_theme_color_override("font_color", HERO_HINT_COLOR)
	return hint


## Строка улучшения героя: название (растягивается), «Ур. N/5» и кнопка покупки.
func _make_hero_upgrade_row(upgrade_id: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Row_%s" % upgrade_id
	row.add_theme_constant_override("separation", 10)

	var title: Label = Label.new()
	title.text = str(GameManager.HERO_UPGRADE_TITLES.get(upgrade_id, upgrade_id))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_theme_font_size_override("font_size", HERO_ROW_FONT_SIZE)
	title.add_theme_color_override("font_color", BUTTON_TEXT_COLOR)
	row.add_child(title)

	var level_label: Label = Label.new()
	level_label.custom_minimum_size = Vector2(HERO_LEVEL_LABEL_WIDTH, 0.0)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_label.add_theme_font_size_override("font_size", HERO_ROW_FONT_SIZE)
	level_label.add_theme_color_override("font_color", TEXT_COLOR)
	row.add_child(level_label)

	var buy_button: Button = _make_button("")
	buy_button.name = "Buy"
	buy_button.custom_minimum_size = HERO_BUY_BUTTON_SIZE
	buy_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_button.add_theme_font_size_override("font_size", HERO_BUY_BUTTON_FONT_SIZE)
	_apply_hud_button_style(buy_button, 10.0, 4.0)
	buy_button.pressed.connect(_on_hero_upgrade_pressed.bind(upgrade_id))
	row.add_child(buy_button)

	_hero_rows.append({"id": upgrade_id, "level": level_label, "buy": buy_button})
	return row


## Полоса прогресса перезарядки гранаты: тонкая, прижата к низу кнопки,
## растянута по её ширине (якоря) и не перехватывает нажатия мыши/касания.
func _make_grenade_progress_bar() -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.name = "CooldownBar"
	bar.anchor_left = 0.0
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = GRENADE_BAR_MARGIN_H
	bar.offset_right = -GRENADE_BAR_MARGIN_H
	bar.offset_top = -(GRENADE_BAR_MARGIN_BOTTOM + GRENADE_BAR_HEIGHT)
	bar.offset_bottom = -GRENADE_BAR_MARGIN_BOTTOM
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = 1.0
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background: StyleBoxFlat = StyleBoxFlat.new()
	background.bg_color = GRENADE_BAR_BG_COLOR
	background.border_color = GRENADE_BAR_BORDER_COLOR
	background.set_border_width_all(1)
	background.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	_grenade_bar_fill_charging = _make_grenade_bar_fill(GRENADE_BAR_CHARGING_COLOR)
	_grenade_bar_fill_ready = _make_grenade_bar_fill(GRENADE_BAR_READY_COLOR)
	bar.add_theme_stylebox_override("fill", _grenade_bar_fill_charging)
	return bar


## Заливка полосы перезарядки заданного цвета (скруглённые края, без рамки).
func _make_grenade_bar_fill(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	return style


## Крупная надпись по центру экрана с отсчётом до возрождения (скрыта по умолчанию).
## Растянута на весь экран через якоря, текст выровнен по центру — масштабируется
## под любое разрешение, мышь не перехватывает.
func _build_respawn_label() -> void:
	_respawn_label = Label.new()
	_respawn_label.name = "RespawnLabel"
	_respawn_label.anchor_left = 0.0
	_respawn_label.anchor_top = 0.0
	_respawn_label.anchor_right = 1.0
	_respawn_label.anchor_bottom = 1.0
	_respawn_label.offset_left = 0.0
	_respawn_label.offset_top = 0.0
	_respawn_label.offset_right = 0.0
	_respawn_label.offset_bottom = 0.0
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_respawn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_respawn_label.add_theme_font_size_override("font_size", RESPAWN_FONT_SIZE)
	_respawn_label.add_theme_color_override("font_color", RESPAWN_TEXT_COLOR)
	_respawn_label.add_theme_color_override("font_outline_color", RESPAWN_OUTLINE_COLOR)
	_respawn_label.add_theme_constant_override("outline_size", RESPAWN_OUTLINE_SIZE)
	_respawn_label.visible = false
	add_child(_respawn_label)


## Слой отрисовки стрелок-указателей на дневные события за пределами экрана.
## Control растянут на весь экран, мышь не перехватывает, рисует через сигнал draw.
func _build_offscreen_indicator_layer() -> void:
	_indicator_layer = Control.new()
	_indicator_layer.name = "OffscreenIndicators"
	_indicator_layer.anchor_left = 0.0
	_indicator_layer.anchor_top = 0.0
	_indicator_layer.anchor_right = 1.0
	_indicator_layer.anchor_bottom = 1.0
	_indicator_layer.offset_left = 0.0
	_indicator_layer.offset_top = 0.0
	_indicator_layer.offset_right = 0.0
	_indicator_layer.offset_bottom = 0.0
	_indicator_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator_layer.draw.connect(_draw_offscreen_indicators)
	add_child(_indicator_layer)


## Слой отрисовки мини-туториала 1-го дня (пунктирная стрелка на земле).
func _build_tutorial_layer() -> void:
	_tutorial_layer = Control.new()
	_tutorial_layer.name = "TutorialGuide"
	_tutorial_layer.anchor_left = 0.0
	_tutorial_layer.anchor_top = 0.0
	_tutorial_layer.anchor_right = 1.0
	_tutorial_layer.anchor_bottom = 1.0
	_tutorial_layer.offset_left = 0.0
	_tutorial_layer.offset_top = 0.0
	_tutorial_layer.offset_right = 0.0
	_tutorial_layer.offset_bottom = 0.0
	_tutorial_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_layer.draw.connect(_draw_tutorial)
	add_child(_tutorial_layer)


## Крупная красная плашка предупреждения о боссе-громиле (скрыта по умолчанию).
func _build_boss_banner() -> void:
	_boss_banner = PanelContainer.new()
	_boss_banner.name = "BossWarningBanner"
	_boss_banner.anchor_left = 0.5
	_boss_banner.anchor_top = 0.5
	_boss_banner.anchor_right = 0.5
	_boss_banner.anchor_bottom = 0.5
	_boss_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_boss_banner.offset_left = 0.0
	_boss_banner.offset_top = 0.0
	_boss_banner.offset_right = 0.0
	_boss_banner.offset_bottom = 0.0
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner_style = StyleBoxFlat.new()
	_boss_banner_style.bg_color = BOSS_WARNING_BG_COLOR
	_boss_banner_style.border_color = BOSS_WARNING_BORDER_COLOR
	_boss_banner_style.set_border_width_all(3)
	_boss_banner_style.set_corner_radius_all(12)
	_boss_banner_style.content_margin_left = 26.0
	_boss_banner_style.content_margin_right = 26.0
	_boss_banner_style.content_margin_top = 14.0
	_boss_banner_style.content_margin_bottom = 14.0
	_boss_banner.add_theme_stylebox_override("panel", _boss_banner_style)
	_boss_banner_label = Label.new()
	_boss_banner_label.name = "Label"
	_boss_banner_label.text = BOSS_WARNING_TEXT
	_boss_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_banner_label.add_theme_font_size_override("font_size", BOSS_WARNING_FONT_SIZE)
	_boss_banner_label.add_theme_color_override("font_color", BOSS_WARNING_TEXT_COLOR)
	_boss_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_boss_banner_label.add_theme_constant_override("outline_size", 6)
	_boss_banner.add_child(_boss_banner_label)
	_boss_banner.visible = false
	_boss_banner.modulate.a = 0.0
	add_child(_boss_banner)


## Виньетка низкого HP Костра: полноэкранный TextureRect с радиальным градиентом
## (прозрачный центр -> красные края). Видимость и пульсация — в _refresh_low_hp_vignette.
func _build_low_hp_vignette() -> void:
	if _vignette != null:
		return
	var gradient: Gradient = Gradient.new()
	var edge_color: Color = Color(LOW_HP_VIGNETTE_COLOR.r, LOW_HP_VIGNETTE_COLOR.g, LOW_HP_VIGNETTE_COLOR.b, 1.0)
	gradient.set_color(0, Color(edge_color.r, edge_color.g, edge_color.b, 0.0))
	gradient.set_color(1, edge_color)
	gradient.add_point(0.55, Color(edge_color.r, edge_color.g, edge_color.b, 0.0))
	gradient.add_point(0.80, Color(edge_color.r, edge_color.g, edge_color.b, 0.55))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = LOW_HP_VIGNETTE_TEXTURE_SIZE
	texture.height = LOW_HP_VIGNETTE_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_vignette = TextureRect.new()
	_vignette.name = "LowHpVignette"
	_vignette.texture = texture
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.anchor_left = 0.0
	_vignette.anchor_top = 0.0
	_vignette.anchor_right = 1.0
	_vignette.anchor_bottom = 1.0
	_vignette.offset_left = 0.0
	_vignette.offset_top = 0.0
	_vignette.offset_right = 0.0
	_vignette.offset_bottom = 0.0
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_vignette.visible = false
	add_child(_vignette)


## Мягкая пульсирующая красная виньетка, когда HP Костра ниже 25%.
func _refresh_low_hp_vignette(delta: float) -> void:
	if _vignette == null:
		return
	var should_show: bool = _campfire_hp_ratio < LOW_HP_VIGNETTE_THRESHOLD and not _campfire_destroyed
	if not should_show:
		_vignette.visible = false
		_vignette.modulate.a = 0.0
		_vignette_time = 0.0
		return
	_vignette.visible = true
	_vignette_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_vignette_time * LOW_HP_VIGNETTE_PULSE_SPEED)
	_vignette.modulate.a = lerpf(LOW_HP_VIGNETTE_MIN_ALPHA, LOW_HP_VIGNETTE_MAX_ALPHA, pulse)


## Красная рамка-предупреждение у края экрана: полноэкранный TextureRect с
## радиальным градиентом (прозрачный центр -> красные края). Строится рядом с
## виньеткой низкого HP и показывается в _refresh_danger_edge.
func _build_danger_edge() -> void:
	if _danger_edge != null:
		return
	var gradient: Gradient = Gradient.new()
	var edge_color: Color = Color(DAMAGE_EDGE_COLOR.r, DAMAGE_EDGE_COLOR.g, DAMAGE_EDGE_COLOR.b, 1.0)
	gradient.set_color(0, Color(edge_color.r, edge_color.g, edge_color.b, 0.0))
	gradient.set_color(1, edge_color)
	gradient.add_point(0.70, Color(edge_color.r, edge_color.g, edge_color.b, 0.0))
	gradient.add_point(0.90, Color(edge_color.r, edge_color.g, edge_color.b, 0.65))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = LOW_HP_VIGNETTE_TEXTURE_SIZE
	texture.height = LOW_HP_VIGNETTE_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_danger_edge = TextureRect.new()
	_danger_edge.name = "DangerEdgeWarning"
	_danger_edge.texture = texture
	_danger_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_danger_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_danger_edge.anchor_left = 0.0
	_danger_edge.anchor_top = 0.0
	_danger_edge.anchor_right = 1.0
	_danger_edge.anchor_bottom = 1.0
	_danger_edge.offset_left = 0.0
	_danger_edge.offset_top = 0.0
	_danger_edge.offset_right = 0.0
	_danger_edge.offset_bottom = 0.0
	_danger_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger_edge.modulate.a = 0.0
	_danger_edge.visible = false
	add_child(_danger_edge)


## Плавная красная вспышка рамки при получении Костром урона:
## быстрый подъём прозрачности и мягкое затухание за DAMAGE_EDGE_FADE_OUT (1.2 с).
func _flash_damage_edge() -> void:
	if _danger_edge == null:
		return
	if _danger_edge_tween != null and _danger_edge_tween.is_valid():
		_danger_edge_tween.kill()
	_danger_edge.visible = true
	_danger_edge_tween = create_tween()
	_danger_edge_tween.tween_property(_danger_edge, "modulate:a", DAMAGE_EDGE_MAX_ALPHA, DAMAGE_EDGE_FADE_IN)
	_danger_edge_tween.tween_property(_danger_edge, "modulate:a", 0.0, DAMAGE_EDGE_FADE_OUT)
	_danger_edge_tween.tween_callback(_hide_damage_edge)


## Скрывает рамку после затухания вспышки.
func _hide_damage_edge() -> void:
	if _danger_edge == null:
		return
	_danger_edge.visible = false
	_danger_edge.modulate.a = 0.0


## Ночной счётчик врагов: компактная строка под верхней панелью по центру экрана.
func _build_night_counter() -> void:
	if _night_counter_label != null:
		return
	_night_counter_label = _make_label(NIGHT_COUNTER_COLOR)
	_night_counter_label.name = "NightEnemyCounter"
	_night_counter_label.anchor_left = 0.5
	_night_counter_label.anchor_right = 0.5
	_night_counter_label.anchor_top = 0.0
	_night_counter_label.anchor_bottom = 0.0
	_night_counter_label.offset_left = -NIGHT_COUNTER_HALF_WIDTH
	_night_counter_label.offset_right = NIGHT_COUNTER_HALF_WIDTH
	_night_counter_label.offset_top = NIGHT_COUNTER_TOP_OFFSET
	_night_counter_label.offset_bottom = NIGHT_COUNTER_TOP_OFFSET + NIGHT_COUNTER_HEIGHT
	_night_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_counter_label.add_theme_font_size_override("font_size", NIGHT_COUNTER_FONT_SIZE)
	_night_counter_label.visible = false
	add_child(_night_counter_label)


## Показывает/обновляет «НОЧЬ · Врагов: N» в фазе NIGHT, скрывает днём и в сумерках.
func _refresh_night_counter() -> void:
	if _night_counter_label == null:
		return
	if DayNightManager.get_phase_name() != DayNightManager.PHASE_NIGHT_NAME:
		_night_counter_label.visible = false
		return
	_night_counter_label.visible = true
	_night_counter_label.text = NIGHT_COUNTER_FORMAT % _count_alive_enemies()


## Число живых врагов в группе "enemies" (мёртвые и удаляемые не считаются).
func _count_alive_enemies() -> int:
	var count: int = 0
	for node in get_tree().get_nodes_in_group(ENEMIES_GROUP):
		if node.is_queued_for_deletion():
			continue
		if node.has_method("is_dead") and node.is_dead():
			continue
		count += 1
	return count


## Плашка ночного модификатора: заголовок и описание на фиолетовой панели
## (чуть выше центра экрана, чтобы не перекрывать плашку босса).
func _build_modifier_banner() -> void:
	if _modifier_banner != null:
		return
	_modifier_banner = PanelContainer.new()
	_modifier_banner.name = "NightModifierBanner"
	_modifier_banner.anchor_left = 0.5
	_modifier_banner.anchor_top = 0.5
	_modifier_banner.anchor_right = 0.5
	_modifier_banner.anchor_bottom = 0.5
	_modifier_banner.offset_left = 0.0
	_modifier_banner.offset_top = MODIFIER_BANNER_TOP_OFFSET
	_modifier_banner.offset_right = 0.0
	_modifier_banner.offset_bottom = MODIFIER_BANNER_TOP_OFFSET
	_modifier_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_modifier_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_modifier_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = MODIFIER_BANNER_BG_COLOR
	style.border_color = MODIFIER_BANNER_BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_modifier_banner.add_theme_stylebox_override("panel", style)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modifier_banner_title = _make_banner_label(MODIFIER_BANNER_TITLE_FONT_SIZE, MODIFIER_BANNER_TITLE_COLOR)
	_modifier_banner_desc = _make_banner_label(MODIFIER_BANNER_DESC_FONT_SIZE, MODIFIER_BANNER_DESC_COLOR)
	box.add_child(_modifier_banner_title)
	box.add_child(_modifier_banner_desc)
	_modifier_banner.add_child(box)
	_modifier_banner.visible = false
	_modifier_banner.modulate.a = 0.0
	add_child(_modifier_banner)


## Строка плашки модификатора: по центру, светлая с тёмной обводкой, без перехвата мыши.
func _make_banner_label(font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	return label


## Показывает плашку модификатора на MODIFIER_BANNER_HOLD_TIME секунд.
func _show_modifier_banner(modifier_id: String) -> void:
	if _modifier_banner == null or _modifier_banner_title == null or _modifier_banner_desc == null:
		return
	var info: Dictionary = DayNightManager.get_night_modifier_info(modifier_id)
	if info.is_empty():
		return
	if _modifier_banner_tween != null and _modifier_banner_tween.is_valid():
		_modifier_banner_tween.kill()
	_modifier_banner_title.text = str(info.get("title", ""))
	_modifier_banner_desc.text = str(info.get("desc", ""))
	_modifier_banner.visible = true
	_modifier_banner.modulate.a = 0.0
	_modifier_banner_tween = create_tween()
	_modifier_banner_tween.tween_property(_modifier_banner, "modulate:a", 1.0, MODIFIER_BANNER_FADE_IN)
	_modifier_banner_tween.tween_interval(MODIFIER_BANNER_HOLD_TIME)
	_modifier_banner_tween.tween_property(_modifier_banner, "modulate:a", 0.0, MODIFIER_BANNER_FADE_OUT)
	_modifier_banner_tween.tween_callback(_hide_modifier_banner)


func _hide_modifier_banner() -> void:
	if _modifier_banner != null:
		_modifier_banner.visible = false


# --- Пауза ---------------------------------------------------------------

## Компактное окно паузы: затемнение экрана, панель и 3 кнопки.
func _build_pause_menu() -> void:
	if _pause_menu != null:
		return
	_pause_menu = Control.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_menu.visible = false
	add_child(_pause_menu)

	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.color = PAUSE_MENU_DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_menu.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PausePanel"
	panel.add_theme_stylebox_override("panel", _make_pause_panel_style())
	center.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title: Label = Label.new()
	title.text = PAUSE_MENU_TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", PAUSE_MENU_TITLE_FONT_SIZE)
	title.add_theme_color_override("font_color", PAUSE_MENU_TITLE_COLOR)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 5)
	box.add_child(title)

	# Строка «Громкость:» + ползунок общей громкости (шина Master).
	box.add_child(_make_pause_volume_row())

	var continue_button: Button = _make_pause_menu_button(PAUSE_MENU_CONTINUE_TEXT)
	continue_button.pressed.connect(_on_pause_continue_pressed)
	box.add_child(continue_button)

	var restart_button: Button = _make_pause_menu_button(PAUSE_MENU_RESTART_TEXT)
	restart_button.pressed.connect(_on_pause_restart_pressed)
	box.add_child(restart_button)

	var menu_button: Button = _make_pause_menu_button(PAUSE_MENU_MAIN_MENU_TEXT)
	menu_button.pressed.connect(_on_pause_menu_pressed)
	box.add_child(menu_button)


## Строка громкости в окне паузы: подпись «Громкость:» и ползунок HSlider 0..1.
func _make_pause_volume_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "VolumeRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var label: Label = Label.new()
	label.text = PAUSE_MENU_VOLUME_LABEL_TEXT
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", BUTTON_TEXT_COLOR)
	row.add_child(label)
	var slider: HSlider = HSlider.new()
	slider.name = "VolumeSlider"
	slider.min_value = PAUSE_MENU_VOLUME_MIN
	slider.max_value = PAUSE_MENU_VOLUME_MAX
	slider.step = PAUSE_MENU_VOLUME_STEP
	slider.value = PAUSE_MENU_VOLUME_DEFAULT
	slider.custom_minimum_size = Vector2(PAUSE_MENU_VOLUME_SLIDER_WIDTH, 24.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(_on_volume_changed)
	row.add_child(slider)
	return row


## Ползунок громкости: линейное значение 0..1 -> dB шины Master (0 — тишина).
## Ручной Mute синхронизирован с ползунком: нулевая громкость = ручной Mute,
## поэтому mute и слайдер всегда согласованы (возврат фокуса/реклама не
## «включают» звук, пока ползунок опущен в ноль).
func _on_volume_changed(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 1.0)
	# linear_to_db(0) = -inf, поэтому подставляем минимальный безопасный уровень.
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(clamped, 0.0001)))
	SoundManager.set_manual_muted(clamped <= PAUSE_MENU_VOLUME_MUTE_THRESHOLD)


## Стиль панели окна паузы: тёмно-графитовый фон, рамка, скругление и тень.
func _make_pause_panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PAUSE_MENU_PANEL_BG_COLOR
	style.border_color = PAUSE_MENU_PANEL_BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0.0, 6.0)
	style.set_content_margin_all(PAUSE_MENU_PANEL_PADDING)
	return style


## Кнопка окна паузы: широкая, с шрифтом 18 и стилем HUD-кнопок.
func _make_pause_menu_button(text: String) -> Button:
	var button: Button = _make_button(text)
	button.custom_minimum_size = PAUSE_MENU_BUTTON_SIZE
	button.add_theme_font_size_override("font_size", PAUSE_MENU_BUTTON_FONT_SIZE)
	_apply_hud_button_style(button, 18.0, 8.0)
	return button


## Кнопка «||»: открывает окно паузы и ставит дерево на паузу.
func _on_pause_pressed() -> void:
	if _pause_open:
		return
	_pause_open = true
	if _pause_menu != null:
		_pause_menu.visible = true
	_reset_joystick()
	get_tree().paused = true
	YandexSDK.gameplay_stop()


## Закрывает окно паузы (без изменения get_tree().paused).
func _close_pause_menu() -> void:
	_pause_open = false
	if _pause_menu != null:
		_pause_menu.visible = false


## «Продолжить»: закрываем окно и снимаем паузу дерева.
func _on_pause_continue_pressed() -> void:
	_close_pause_menu()
	get_tree().paused = false
	YandexSDK.gameplay_start()


## «Перезапустить»: снимаем паузу, помечаем авто-старт нового забега и перезагружаем сцену.
func _on_pause_restart_pressed() -> void:
	_close_pause_menu()
	GameManager.auto_start_run = true
	get_tree().paused = false
	get_tree().reload_current_scene()


## «В главное меню»: сохраняем прогресс, снимаем паузу и перезагружаем сцену.
func _on_pause_menu_pressed() -> void:
	_close_pause_menu()
	GameManager.save_progress()
	get_tree().paused = false
	get_tree().reload_current_scene()


## Кнопка-подсказка «Подбросить дрова (15 Дер.)» внизу по центру (скрыта по умолчанию).
func _build_fuel_button() -> void:
	if _fuel_button != null:
		return
	var fuel_text: String = FUEL_BUTTON_TEXT_TOUCH if DisplayServer.is_touchscreen_available() else FUEL_BUTTON_TEXT
	_fuel_button = _make_button(fuel_text)
	_fuel_button.name = "FuelBoostButton"
	_fuel_button.anchor_left = 0.5
	_fuel_button.anchor_right = 0.5
	_fuel_button.anchor_top = 1.0
	_fuel_button.anchor_bottom = 1.0
	_fuel_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fuel_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fuel_button.offset_left = -FUEL_BUTTON_SIZE.x * 0.5
	_fuel_button.offset_right = FUEL_BUTTON_SIZE.x * 0.5
	_fuel_button.offset_top = -(FUEL_BUTTON_BOTTOM_MARGIN + FUEL_BUTTON_SIZE.y)
	_fuel_button.offset_bottom = -FUEL_BUTTON_BOTTOM_MARGIN
	_fuel_button.custom_minimum_size = FUEL_BUTTON_SIZE
	_fuel_button.add_theme_font_size_override("font_size", FUEL_BUTTON_FONT_SIZE)
	_apply_hud_button_style(_fuel_button, 12.0, 6.0)
	_fuel_button.pressed.connect(_on_fuel_pressed)
	_fuel_button.visible = false
	add_child(_fuel_button)


## Показывает/прячет подсказку форсажа: ночь, игрок рядом с Костром, есть >= 15 дерева.
func _refresh_fuel_button() -> void:
	if _fuel_button == null:
		return
	_fuel_button.visible = _can_show_fuel_hint()


func _can_show_fuel_hint() -> bool:
	if DayNightManager.get_phase_name() != DayNightManager.PHASE_NIGHT_NAME:
		return false
	if GameManager.wood < Campfire.FUEL_COST_WOOD:
		return false
	var fire: Campfire = _resolve_campfire()
	if fire == null or fire.is_destroyed():
		return false
	var player: Player = _resolve_player()
	if player == null or player.is_dead:
		return false
	return player.global_position.distance_to(fire.global_position) <= FUEL_HINT_RADIUS


func _resolve_campfire() -> Campfire:
	if _bound_campfire != null and is_instance_valid(_bound_campfire):
		return _bound_campfire
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(CAMPFIRE_GROUP) as Campfire


func _resolve_player() -> Player:
	if _bound_player != null and is_instance_valid(_bound_player):
		return _bound_player
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(PLAYER_GROUP) as Player


## Клавиша E (или клик по подсказке): «Форсаж Костра».
func _on_fuel_pressed() -> void:
	var fire: Campfire = _resolve_campfire()
	if fire != null:
		fire.apply_fuel_boost()
	_refresh_fuel_button()


func _unhandled_input(event: InputEvent) -> void:
	# Колесо мыши листает купленное оружие (вверх — назад, вниз — вперёд по списку).
	if event is InputEventMouseButton:
		var wheel_event: InputEventMouseButton = event as InputEventMouseButton
		if wheel_event.pressed and not get_tree().paused and not _pause_open and not _hero_panel_open:
			if wheel_event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_weapon(-1)
				get_viewport().set_input_as_handled()
				return
			if wheel_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_weapon(1)
				get_viewport().set_input_as_handled()
				return
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	# Esc открывает/закрывает окно паузы (или закрывает окно героя); не срабатывает
	# поверх карточек улучшений, экрана поражения и главного меню.
	if key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE:
		if _handle_escape_pause():
			get_viewport().set_input_as_handled()
		return
	if get_tree().paused or _pause_open:
		return
	# 1 / 2 / 3 — выбор (или покупка) оружия героя.
	var weapon_index: int = _weapon_index_from_key(key_event)
	if weapon_index >= 0:
		_select_weapon_by_index(weapon_index)
		get_viewport().set_input_as_handled()
		return
	# B (латиница) или И (русская раскладка ЦФЫВ) — окно прокачки героя.
	if _is_hero_panel_key(key_event):
		if _hero_panel_open:
			_close_hero_panel()
		else:
			_open_hero_panel()
		get_viewport().set_input_as_handled()
		return
	# E (латиница) или У (русская раскладка ЦФЫВ) — «Форсаж Костра».
	if not Campfire.is_fuel_key_event(event):
		return
	if not _can_show_fuel_hint():
		return
	_on_fuel_pressed()
	get_viewport().set_input_as_handled()


## Esc: закрыть окно героя, либо открыть/закрыть окно паузы. Возвращает true,
## если нажатие обработано. Не срабатывает поверх карточек/поражения/меню.
func _handle_escape_pause() -> bool:
	if _hero_panel_open:
		_close_hero_panel()
		return true
	if _is_external_blocking_ui_open():
		return false
	if _pause_open:
		_on_pause_continue_pressed()
	else:
		_on_pause_pressed()
	return true


## Открыт ли внешний блокирующий экран (главное меню, карточки улучшений,
## экран поражения) — без учёта самого окна паузы.
func _is_external_blocking_ui_open() -> bool:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return false
	for child in scene.get_children():
		if child is MainMenuUI and (child as MainMenuUI).visible:
			return true
		if child is UpgradeCardUI and (child as UpgradeCardUI).is_offer_visible():
			return true
		if child is GameOverUI and (child as GameOverUI).visible:
			return true
	return false


## Каждый кадр ищет активные LootCrate / RescuableSurvivor и для тех, что вне
## экрана камеры, добавляет стрелку у края экрана в сторону объекта.
func _refresh_offscreen_indicators() -> void:
	if _indicator_layer == null:
		return
	_indicator_positions.clear()
	_indicator_directions.clear()
	_indicator_fill_colors.clear()
	_indicator_outline_colors.clear()
	# Поверх открытых окон «ГЕРОЙ» / «ПАУЗА» стрелки-указатели не рисуем.
	if _hero_panel_open or _pause_open:
		_indicator_layer.queue_redraw()
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var canvas_xform: Transform2D = viewport.get_canvas_transform()
	var view_size: Vector2 = viewport.get_visible_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return
	_collect_offscreen(LOOT_CRATE_GROUP, canvas_xform, view_size, INDICATOR_LOOT_CRATE_COLOR, INDICATOR_LOOT_CRATE_OUTLINE_COLOR)
	_collect_offscreen(RESCUABLE_SURVIVOR_GROUP, canvas_xform, view_size, INDICATOR_SURVIVOR_COLOR, INDICATOR_SURVIVOR_OUTLINE_COLOR)
	_indicator_layer.queue_redraw()


## Собирает объекты группы, находящиеся за пределами экрана, и считает для них
## точку у края экрана, направление стрелки и цвета её заливки/обводки.
func _collect_offscreen(group: String, canvas_xform: Transform2D, view_size: Vector2, fill_color: Color, outline_color: Color) -> void:
	for node in get_tree().get_nodes_in_group(group):
		if not node is Node2D:
			continue
		if node.is_queued_for_deletion():
			continue
		var world_pos: Vector2 = (node as Node2D).global_position
		var screen_pos: Vector2 = canvas_xform * world_pos
		if _is_on_screen(screen_pos, view_size):
			continue
		var center: Vector2 = view_size * 0.5
		var to_target: Vector2 = screen_pos - center
		if to_target.length_squared() < 0.0001:
			continue
		var dir: Vector2 = to_target.normalized()
		_indicator_positions.append(_edge_point(center, dir, view_size))
		_indicator_directions.append(dir)
		_indicator_fill_colors.append(fill_color)
		_indicator_outline_colors.append(outline_color)


func _is_on_screen(screen_pos: Vector2, view_size: Vector2) -> bool:
	return screen_pos.x >= 0.0 and screen_pos.x <= view_size.x and screen_pos.y >= 0.0 and screen_pos.y <= view_size.y


## Точка на вписанном в экран прямоугольнике (с отступом) по направлению dir от центра.
func _edge_point(center: Vector2, dir: Vector2, view_size: Vector2) -> Vector2:
	var half: Vector2 = view_size * 0.5 - Vector2(INDICATOR_EDGE_MARGIN, INDICATOR_EDGE_MARGIN)
	half.x = maxf(half.x, 1.0)
	half.y = maxf(half.y, 1.0)
	var t_x: float = half.x / maxf(absf(dir.x), 0.0001)
	var t_y: float = half.y / maxf(absf(dir.y), 0.0001)
	var t: float = minf(t_x, t_y)
	return center + dir * t


## Рисует компактные треугольные стрелки в точках у края экрана: золотисто-жёлтые
## для сундуков и ярко-зелёные для выживших (цвета берутся из параллельных массивов).
func _draw_offscreen_indicators() -> void:
	if _indicator_layer == null:
		return
	# Не рисуем жёлтые/зелёные стрелки поверх окна прокачки героя и окна паузы.
	if _hero_panel_open or _pause_open:
		return
	for i in _indicator_positions.size():
		var pos: Vector2 = _indicator_positions[i]
		var dir: Vector2 = _indicator_directions[i]
		var fill_color: Color = _indicator_fill_colors[i] if i < _indicator_fill_colors.size() else INDICATOR_LOOT_CRATE_COLOR
		var outline_color: Color = _indicator_outline_colors[i] if i < _indicator_outline_colors.size() else INDICATOR_LOOT_CRATE_OUTLINE_COLOR
		var perp: Vector2 = dir.orthogonal()
		var tip: Vector2 = pos + dir * INDICATOR_ARROW_LENGTH
		var base_center: Vector2 = pos - dir * (INDICATOR_ARROW_LENGTH * 0.35)
		var left: Vector2 = base_center + perp * INDICATOR_ARROW_HALF_WIDTH
		var right: Vector2 = base_center - perp * INDICATOR_ARROW_HALF_WIDTH
		var triangle: PackedVector2Array = PackedVector2Array([tip, left, right])
		_indicator_layer.draw_colored_polygon(triangle, fill_color)
		var outline: PackedVector2Array = PackedVector2Array([tip, left, right, tip])
		_indicator_layer.draw_polyline(outline, outline_color, INDICATOR_OUTLINE_WIDTH, true)


# --- Мини-туториал 1-го дня -------------------------------------------------

## Обновляет цель туториала каждый кадр. Активен только в 1-й волне, пока не
## наступила ночь и у игрока ещё нет ни одной постройки.
func _refresh_tutorial(delta: float) -> void:
	if _tutorial_layer == null or not _tutorial_enabled:
		return
	if DayNightManager.current_wave > 1 or DayNightManager.get_phase_name() == DayNightManager.PHASE_NIGHT_NAME:
		_disable_tutorial()
		return
	if _has_any_building():
		_disable_tutorial()
		return
	var player: Player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Player
	if player == null or player.is_dead:
		_tutorial_has_target = false
		_tutorial_layer.queue_redraw()
		return
	var target: Node2D = _pick_tutorial_target(player)
	if target == null:
		_tutorial_has_target = false
		_tutorial_layer.queue_redraw()
		return
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return
	var canvas_xform: Transform2D = viewport.get_canvas_transform()
	_tutorial_start_screen = canvas_xform * player.global_position
	_tutorial_end_screen = canvas_xform * target.global_position
	_tutorial_has_target = true
	_tutorial_time += delta
	_tutorial_layer.queue_redraw()


## Навсегда выключает туториал (первая постройка или наступление ночи).
func _disable_tutorial() -> void:
	if not _tutorial_enabled:
		return
	_tutorial_enabled = false
	_tutorial_has_target = false
	if _tutorial_layer != null:
		_tutorial_layer.queue_redraw()


## Построено ли уже хоть что-нибудь: зона в режиме улучшения или объект-постройка
## (баррикада/турель/мастерская/ловушка/рабочий) в текущей сцене.
func _has_any_building() -> bool:
	for node in get_tree().get_nodes_in_group(TUTORIAL_BUILD_ZONE_GROUP):
		if node is BuildZone:
			var zone: BuildZone = node as BuildZone
			if zone.is_upgrade_mode() or zone.get_built_instance() != null:
				return true
	var scene: Node = get_tree().current_scene
	if scene != null:
		for child in scene.get_children():
			if child is Barricade or child is Turret or child is Workshop or child is ElectricTrap or child is Worker:
				return true
	return false


## Цель туториала по текущему состоянию игрока:
## рюкзак не пуст -> склад; на складе >= 20 дерева -> зона пулемёта; иначе -> ближайшее дерево.
func _pick_tutorial_target(player: Player) -> Node2D:
	if not player.backpack.is_empty():
		return get_tree().get_first_node_in_group(TUTORIAL_STORAGE_GROUP) as Node2D
	if GameManager.wood >= TUTORIAL_WOOD_NEEDED:
		var build_zone: Node2D = _find_machinegun_build_zone()
		if build_zone != null:
			return build_zone
	return _find_nearest_wood_node(player)


## Зона постройки пулемёта (building_name == "machinegun") из группы "build_zone".
func _find_machinegun_build_zone() -> Node2D:
	for node in get_tree().get_nodes_in_group(TUTORIAL_BUILD_ZONE_GROUP):
		if node is BuildZone and (node as BuildZone).building_name == TUTORIAL_MACHINEGUN_NAME:
			return node as Node2D
	return null


## Ближайшее к игроку добываемое дерево из группы "wood_node".
func _find_nearest_wood_node(player: Player) -> Node2D:
	var best: Node2D = null
	var best_dist: float = INF
	for node in get_tree().get_nodes_in_group(TUTORIAL_WOOD_NODE_GROUP):
		if not (node is Node2D) or node.is_queued_for_deletion():
			continue
		if node is ResourceNode and not (node as ResourceNode).is_mineable():
			continue
		var target: Node2D = node as Node2D
		var dist: float = player.global_position.distance_squared_to(target.global_position)
		if dist < best_dist:
			best_dist = dist
			best = target
	return best


## Рисует пульсирующую пунктирную линию со стрелкой от игрока к цели (экранные
## координаты, полученные из мировых через canvas_transform камеры).
func _draw_tutorial() -> void:
	if _tutorial_layer == null or not _tutorial_enabled or not _tutorial_has_target:
		return
	var to_target: Vector2 = _tutorial_end_screen - _tutorial_start_screen
	var length: float = to_target.length()
	if length < 1.0:
		return
	var dir: Vector2 = to_target / length
	var tip: Vector2 = _tutorial_end_screen - dir * TUTORIAL_TARGET_GAP
	var base_center: Vector2 = tip - dir * TUTORIAL_ARROW_LENGTH
	var line_start: Vector2 = _tutorial_start_screen + dir * TUTORIAL_START_OFFSET
	var line_len: float = line_start.distance_to(base_center)
	if line_len <= 0.0:
		return
	var pulse: float = 0.5 + 0.5 * sin(_tutorial_time * TUTORIAL_PULSE_SPEED)
	var alpha: float = lerpf(TUTORIAL_MIN_ALPHA, TUTORIAL_MAX_ALPHA, pulse)
	var line_color: Color = Color(TUTORIAL_LINE_COLOR.r, TUTORIAL_LINE_COLOR.g, TUTORIAL_LINE_COLOR.b, alpha)
	var outline_color: Color = Color(TUTORIAL_OUTLINE_COLOR.r, TUTORIAL_OUTLINE_COLOR.g, TUTORIAL_OUTLINE_COLOR.b, alpha * 0.8)
	# Пунктир, «бегущий» штрихами от игрока к цели.
	var period: float = TUTORIAL_DASH_LENGTH + TUTORIAL_DASH_GAP
	var flow: float = fposmod(_tutorial_time * TUTORIAL_DASH_FLOW_SPEED, period)
	var distance: float = -flow
	while distance < line_len:
		var seg_start: float = maxf(distance, 0.0)
		var seg_end: float = minf(distance + TUTORIAL_DASH_LENGTH, line_len)
		if seg_end > seg_start:
			var p1: Vector2 = line_start + dir * seg_start
			var p2: Vector2 = line_start + dir * seg_end
			_tutorial_layer.draw_line(p1, p2, outline_color, TUTORIAL_LINE_WIDTH + 2.0, true)
			_tutorial_layer.draw_line(p1, p2, line_color, TUTORIAL_LINE_WIDTH, true)
		distance += period
	# Наконечник стрелки у цели.
	var perp: Vector2 = dir.orthogonal()
	var left: Vector2 = base_center + perp * TUTORIAL_ARROW_HALF_WIDTH
	var right: Vector2 = base_center - perp * TUTORIAL_ARROW_HALF_WIDTH
	var triangle: PackedVector2Array = PackedVector2Array([tip, left, right])
	_tutorial_layer.draw_colored_polygon(triangle, line_color)
	var outline: PackedVector2Array = PackedVector2Array([tip, left, right, tip])
	_tutorial_layer.draw_polyline(outline, outline_color, 1.5, true)


func _make_label(color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label


func _make_spacer() -> Control:
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	# FOCUS_NONE: иначе сфокусированная кнопка перехватит Пробел (ui_accept) и выстрелит дважды.
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	_apply_hud_button_style(button)
	return button


## Контрастная кнопка HUD: тёмно-графитовый фон, оранжевая рамка 2 px, скругление 8 px.
## margin_h / margin_v — внутренние отступы (для компактных кнопок вроде рекламной).
func _apply_hud_button_style(button: Button, margin_h: float = 16.0, margin_v: float = 8.0) -> void:
	button.add_theme_stylebox_override("normal", _make_hud_button_style(BUTTON_BG_COLOR, ACCENT_COLOR, margin_h, margin_v))
	button.add_theme_stylebox_override("hover", _make_hud_button_style(BUTTON_HOVER_BG_COLOR, ACCENT_COLOR.lightened(0.25), margin_h, margin_v))
	button.add_theme_stylebox_override("pressed", _make_hud_button_style(BUTTON_PRESSED_BG_COLOR, ACCENT_COLOR.darkened(0.15), margin_h, margin_v))
	button.add_theme_stylebox_override("focus", _make_hud_button_style(BUTTON_BG_COLOR, ACCENT_COLOR, margin_h, margin_v))
	button.add_theme_stylebox_override("disabled", _make_hud_button_style(BUTTON_DISABLED_BG_COLOR, BUTTON_DISABLED_BORDER_COLOR, margin_h, margin_v))
	button.add_theme_color_override("font_color", BUTTON_TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.65))
	button.add_theme_color_override("font_focus_color", BUTTON_TEXT_COLOR)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.60))


func _make_hud_button_style(bg: Color, border: Color, margin_h: float = 16.0, margin_v: float = 8.0) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style


# --- Джойстик (мышь + касание) --------------------------------------------

## Касания пальцем обрабатываются глобально в _input (плавающий стик по всей
## левой нижней зоне экрана). Здесь остаётся только мышь для ПК-тестов.
func _on_joystick_gui_input(event: InputEvent) -> void:
	# При плавающем стике все события пальца уже обрабатывает _input.
	if _joy_floating:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and _joy_touch_index == -1:
			_joy_touch_index = touch.index
			_update_joystick(touch.position)
		elif not touch.pressed and touch.index == _joy_touch_index:
			_reset_joystick()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _joy_touch_index:
			_update_joystick(drag.position)
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_joy_mouse_active = true
			_update_joystick(button.position)
		else:
			_reset_joystick()
	elif event is InputEventMouseMotion and _joy_mouse_active:
		_update_joystick((event as InputEventMouseMotion).position)


## Глобальная обработка касаний для плавающего джойстика: касание в любой
## свободной точке левой нижней зоны экрана переносит центр стика под палец,
## перетаскивание вращает ручку, отпускание возвращает стик на базу.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_try_start_floating_joystick(touch)
		elif touch.index == _joy_touch_index:
			_reset_joystick()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _joy_touch_index and _joy_floating:
			_update_joystick_global(drag.position)


## Запускает плавающий стик, если палец коснулся свободной точки левой нижней зоны.
func _try_start_floating_joystick(touch: InputEventScreenTouch) -> void:
	if _joy_base == null or not _joy_base.visible or _joy_touch_index != -1:
		return
	# На паузе и поверх блокирующих экранов (меню, карточки, поражение) стик не трогаем.
	if get_tree().paused or _is_blocking_ui_open():
		return
	# Касание по кнопке HUD (например, «Форсаж Костра») обрабатывает сама кнопка.
	if _is_touch_on_hud_button(touch.position):
		return
	if not _is_in_joystick_float_zone(touch.position):
		return
	_joy_touch_index = touch.index
	_joy_floating = true
	_joy_float_center = touch.position
	_move_joystick_base_to(touch.position)
	_update_joystick_global(touch.position)


## Попало ли касание на видимую интерактивную кнопку HUD в зоне стика.
func _is_touch_on_hud_button(pos: Vector2) -> bool:
	if _fuel_button != null and _fuel_button.visible and _fuel_button.get_global_rect().has_point(pos):
		return true
	return false


## Левая нижняя зона экрана, касание в которой поднимает плавающий стик:
## x < 45% ширины, y > 35% высоты.
func _is_in_joystick_float_zone(pos: Vector2) -> bool:
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return false
	return pos.x < view_size.x * JOY_FLOAT_ZONE_MAX_X and pos.y > view_size.y * JOY_FLOAT_ZONE_MIN_Y


## Плавно переносит базу джойстика так, чтобы её центр оказался в точке center.
func _move_joystick_base_to(center: Vector2) -> void:
	if _joy_base == null:
		return
	if _joy_reposition_tween != null and _joy_reposition_tween.is_valid():
		_joy_reposition_tween.kill()
	var target_pos: Vector2 = center - _joy_base.size * 0.5
	_joy_reposition_tween = create_tween()
	_joy_reposition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_joy_reposition_tween.tween_property(_joy_base, "position", target_pos, JOY_FLOAT_MOVE_TIME)


## Возвращает базу джойстика на штатное место у левого нижнего края экрана.
func _return_joystick_home() -> void:
	if _joy_base == null:
		return
	if _joy_reposition_tween != null and _joy_reposition_tween.is_valid():
		_joy_reposition_tween.kill()
	_joy_reposition_tween = null
	_joy_base.offset_left = JOY_OFFSET_LEFT
	_joy_base.offset_right = JOY_OFFSET_LEFT + JOY_SIZE
	_joy_base.offset_top = -(JOY_OFFSET_BOTTOM + JOY_SIZE)
	_joy_base.offset_bottom = -JOY_OFFSET_BOTTOM


## Переводит положение ручки в вектор -1..1 и нажимает соответствующие ui_* действия.
func _update_joystick(local_pos: Vector2) -> void:
	var radius: float = _joy_base.size.x * 0.5
	var raw: Vector2 = (local_pos - _joy_base.size * 0.5) / maxf(radius, 1.0)
	_apply_joystick_vector(raw)


## То же, но по экранной (viewport) точке — для плавающего стика.
func _update_joystick_global(global_pos: Vector2) -> void:
	var center: Vector2 = _joy_float_center if _joy_floating else _joy_base.get_global_rect().get_center()
	var radius: float = _joy_base.size.x * 0.5
	var raw: Vector2 = (global_pos - center) / maxf(radius, 1.0)
	_apply_joystick_vector(raw)


## Применяет нормализованный вектор стика (-1..1) к действиям ui_* и перерисовке.
func _apply_joystick_vector(raw: Vector2) -> void:
	if raw.length() > 1.0:
		raw = raw.normalized()
	_joy_vector = Vector2.ZERO if raw.length() < JOY_DEADZONE else raw
	_set_action(&"ui_left", maxf(-_joy_vector.x, 0.0))
	_set_action(&"ui_right", maxf(_joy_vector.x, 0.0))
	_set_action(&"ui_up", maxf(-_joy_vector.y, 0.0))
	_set_action(&"ui_down", maxf(_joy_vector.y, 0.0))
	_joy_base.queue_redraw()


func _set_action(action: StringName, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	elif Input.is_action_pressed(action):
		Input.action_release(action)


func _reset_joystick() -> void:
	var was_floating: bool = _joy_floating
	_joy_touch_index = -1
	_joy_mouse_active = false
	_joy_floating = false
	_joy_vector = Vector2.ZERO
	for action in MOVE_ACTIONS:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	if _joy_base != null:
		# Плавающий стик после отпускания пальца возвращается на базу.
		if was_floating:
			_return_joystick_home()
		_joy_base.queue_redraw()


func _draw_joystick() -> void:
	var center: Vector2 = _joy_base.size * 0.5
	var radius: float = _joy_base.size.x * 0.5
	_joy_base.draw_circle(center, radius, Color(1.0, 1.0, 1.0, 0.12))
	_joy_base.draw_arc(center, radius, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.5), 2.0)
	var knob_pos: Vector2 = center + _joy_vector * (radius - JOY_KNOB_RADIUS)
	_joy_base.draw_circle(knob_pos, JOY_KNOB_RADIUS, Color(1.0, 1.0, 1.0, 0.45))


# --- Привязка к игровым узлам ---------------------------------------------

## Подписываемся на смерть/возрождение игрока один раз, как только он появился.
func _try_bind_player() -> void:
	if _bound_player != null and is_instance_valid(_bound_player):
		return
	var player: Player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Player
	if player == null:
		return
	_bound_player = player
	if not player.player_died.is_connected(_on_player_died):
		player.player_died.connect(_on_player_died)
	if not player.player_respawned.is_connected(_on_player_respawned):
		player.player_respawned.connect(_on_player_respawned)
	# Если HUD появился, когда игрок уже мёртв, — сразу показываем отсчёт.
	if player.is_dead:
		_on_player_died()


func _on_player_died() -> void:
	if _respawn_label == null:
		return
	_respawn_label.visible = true
	_refresh_respawn_label()


func _on_player_respawned() -> void:
	if _respawn_label == null:
		return
	_respawn_label.visible = false


## Каждый кадр обновляет текст отсчёта по остатку RespawnTimer.time_left.
func _refresh_respawn_label() -> void:
	if _respawn_label == null:
		return
	if _bound_player == null or not is_instance_valid(_bound_player) or not _bound_player.is_dead:
		if _respawn_label.visible:
			_respawn_label.visible = false
		return
	_respawn_label.visible = true
	_respawn_label.text = RESPAWN_TEXT_FORMAT % _bound_player.get_respawn_time_left()


## Подписываемся на HP костра один раз, как только он появился в сцене.
func _try_bind_campfire() -> void:
	if _campfire_bound:
		return
	var fire: Campfire = get_tree().get_first_node_in_group(CAMPFIRE_GROUP) as Campfire
	if fire == null:
		return
	_campfire_bound = true
	_bound_campfire = fire
	if not fire.hp_changed.is_connected(_on_campfire_hp_changed):
		fire.hp_changed.connect(_on_campfire_hp_changed)
	if not fire.damaged.is_connected(_on_campfire_damaged):
		fire.damaged.connect(_on_campfire_damaged)
	if not fire.campfire_destroyed.is_connected(_on_campfire_destroyed):
		fire.campfire_destroyed.connect(_on_campfire_destroyed)
	_on_campfire_hp_changed(fire.current_hp, fire.max_hp)


## Подписываемся на сигнал boss_spawned у WaveSpawner (группа "wave_spawner").
func _try_bind_wave_spawner() -> void:
	if _wave_spawner_bound:
		return
	var spawner: WaveSpawner = get_tree().get_first_node_in_group(WAVE_SPAWNER_GROUP) as WaveSpawner
	if spawner == null:
		return
	_wave_spawner_bound = true
	if not spawner.boss_spawned.is_connected(_on_boss_spawned):
		spawner.boss_spawned.connect(_on_boss_spawned)
	if not spawner.necromancer_spawned.is_connected(_on_necromancer_spawned):
		spawner.necromancer_spawned.connect(_on_necromancer_spawned)


## Плашка «Волна зачищена!» по центру экрана (чуть выше центра, скрыта по умолчанию).
func _build_wave_cleared_banner() -> void:
	if _wave_cleared_banner != null:
		return
	_wave_cleared_banner = PanelContainer.new()
	_wave_cleared_banner.name = "WaveClearedBanner"
	_wave_cleared_banner.anchor_left = 0.5
	_wave_cleared_banner.anchor_top = 0.5
	_wave_cleared_banner.anchor_right = 0.5
	_wave_cleared_banner.anchor_bottom = 0.5
	_wave_cleared_banner.offset_left = 0.0
	_wave_cleared_banner.offset_right = 0.0
	_wave_cleared_banner.offset_top = -96.0
	_wave_cleared_banner.offset_bottom = -96.0
	_wave_cleared_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wave_cleared_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_wave_cleared_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = WAVE_CLEARED_BG_COLOR
	style.border_color = WAVE_CLEARED_BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_wave_cleared_banner.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.name = "Label"
	label.text = WAVE_CLEARED_TEXT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", WAVE_CLEARED_FONT_SIZE)
	label.add_theme_color_override("font_color", WAVE_CLEARED_TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	_wave_cleared_banner.add_child(label)
	_wave_cleared_banner.visible = false
	_wave_cleared_banner.modulate.a = 0.0
	add_child(_wave_cleared_banner)


## Волна зачищена: показываем плашку «Волна зачищена!» (всплывает и гаснет).
func _on_wave_cleared(_wave: int) -> void:
	if _wave_cleared_banner == null:
		return
	if _wave_cleared_tween != null and _wave_cleared_tween.is_valid():
		_wave_cleared_tween.kill()
	_wave_cleared_banner.visible = true
	_wave_cleared_banner.modulate.a = 0.0
	_wave_cleared_tween = create_tween()
	_wave_cleared_tween.tween_property(_wave_cleared_banner, "modulate:a", 1.0, WAVE_CLEARED_FADE_IN)
	_wave_cleared_tween.tween_interval(WAVE_CLEARED_HOLD_TIME)
	_wave_cleared_tween.tween_property(_wave_cleared_banner, "modulate:a", 0.0, WAVE_CLEARED_FADE_OUT)
	_wave_cleared_tween.tween_callback(_hide_wave_cleared_banner)


func _hide_wave_cleared_banner() -> void:
	if _wave_cleared_banner != null:
		_wave_cleared_banner.visible = false


## Босс-громила появился: показываем красную плашку по центру на 3 секунды.
func _on_boss_spawned() -> void:
	_show_boss_warning(BOSS_WARNING_TEXT, BOSS_WARNING_BG_COLOR, BOSS_WARNING_BORDER_COLOR, BOSS_WARNING_TEXT_COLOR)


## Некромант появился (с 10-й волны вместо Громилы): фиолетовая плашка.
func _on_necromancer_spawned() -> void:
	_show_boss_warning(NECROMANCER_WARNING_TEXT, NECROMANCER_WARNING_BG_COLOR, NECROMANCER_WARNING_BORDER_COLOR, NECROMANCER_WARNING_TEXT_COLOR)


## Показывает плашку-предупреждение о боссе с заданными текстом и цветами.
func _show_boss_warning(text: String, bg_color: Color, border_color: Color, text_color: Color) -> void:
	if _boss_banner == null:
		return
	if _boss_banner_style != null:
		_boss_banner_style.bg_color = bg_color
		_boss_banner_style.border_color = border_color
	if _boss_banner_label != null:
		_boss_banner_label.text = text
		_boss_banner_label.add_theme_color_override("font_color", text_color)
	if _boss_banner_tween != null and _boss_banner_tween.is_valid():
		_boss_banner_tween.kill()
	_boss_banner.visible = true
	_boss_banner.modulate.a = 0.0
	_boss_banner_tween = create_tween()
	_boss_banner_tween.tween_property(_boss_banner, "modulate:a", 1.0, BOSS_WARNING_FADE_IN)
	_boss_banner_tween.tween_interval(BOSS_WARNING_HOLD_TIME)
	_boss_banner_tween.tween_property(_boss_banner, "modulate:a", 0.0, BOSS_WARNING_FADE_OUT)
	_boss_banner_tween.tween_callback(_hide_boss_banner)


## Золотая плашка «Идеальная оборона» (скрыта по умолчанию), чуть выше центра.
func _build_perfect_defense_banner() -> void:
	if _perfect_banner != null:
		return
	_perfect_banner = PanelContainer.new()
	_perfect_banner.name = "PerfectDefenseBanner"
	_perfect_banner.anchor_left = 0.5
	_perfect_banner.anchor_top = 0.5
	_perfect_banner.anchor_right = 0.5
	_perfect_banner.anchor_bottom = 0.5
	_perfect_banner.offset_left = 0.0
	_perfect_banner.offset_right = 0.0
	_perfect_banner.offset_top = PERFECT_DEFENSE_TOP_OFFSET
	_perfect_banner.offset_bottom = PERFECT_DEFENSE_TOP_OFFSET
	_perfect_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_perfect_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_perfect_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PERFECT_DEFENSE_BG_COLOR
	style.border_color = PERFECT_DEFENSE_BORDER_COLOR
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	_perfect_banner.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	label.name = "Label"
	label.text = PERFECT_DEFENSE_TEXT_FORMAT % DayNightManager.PERFECT_DEFENSE_GEAR_REWARD
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", PERFECT_DEFENSE_FONT_SIZE)
	label.add_theme_color_override("font_color", PERFECT_DEFENSE_TEXT_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	_perfect_banner.add_child(label)
	_perfect_banner.visible = false
	_perfect_banner.modulate.a = 0.0
	add_child(_perfect_banner)


## Рассвет после ночи без единого урона по Костру: золотая плашка на 2.6 сек.
## Показ отложен на PERFECT_DEFENSE_SHOW_DELAY (1.3 с), чтобы плашка не
## накладывалась на «Волна зачищена!» при досрочном завершении волны.
func _on_perfect_defense(_wave: int) -> void:
	if _perfect_banner == null:
		return
	if _perfect_banner_tween != null and _perfect_banner_tween.is_valid():
		_perfect_banner_tween.kill()
	_perfect_banner.visible = true
	_perfect_banner.modulate.a = 0.0
	_perfect_banner_tween = create_tween()
	_perfect_banner_tween.tween_interval(PERFECT_DEFENSE_SHOW_DELAY)
	_perfect_banner_tween.tween_property(_perfect_banner, "modulate:a", 1.0, PERFECT_DEFENSE_FADE_IN)
	_perfect_banner_tween.tween_interval(PERFECT_DEFENSE_HOLD_TIME)
	_perfect_banner_tween.tween_property(_perfect_banner, "modulate:a", 0.0, PERFECT_DEFENSE_FADE_OUT)
	_perfect_banner_tween.tween_callback(_hide_perfect_banner)


func _hide_perfect_banner() -> void:
	if _perfect_banner != null:
		_perfect_banner.visible = false


## Скрывает плашку предупреждения после показа.
func _hide_boss_banner() -> void:
	if _boss_banner != null:
		_boss_banner.visible = false


## Кнопка гранаты видна только при модуле; подпись показывает перезарядку.
func _refresh_grenade_button() -> void:
	var player: Player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Player
	var has_module: bool = player != null and player.has_grenade_module()
	_grenade_button.visible = has_module
	if not has_module:
		return
	var cooldown: float = player.get_grenade_cooldown_left()
	_grenade_button.disabled = cooldown > 0.0
	if cooldown > 0.0:
		_grenade_button.text = "Перезарядка: %.1fс" % cooldown
	else:
		_grenade_button.text = "Граната [Пробел]"
	_refresh_grenade_progress(cooldown)


## Полоса перезарядки: заполняется слева направо по мере готовности гранаты;
## янтарная во время перезарядки и зелёная, когда граната готова.
func _refresh_grenade_progress(cooldown: float) -> void:
	if _grenade_progress == null:
		return
	var total: float = maxf(Player.GRENADE_COOLDOWN * float(GameManager.get_modifier("ability_cooldown_mult", 1.0)), 0.01)
	var ready_ratio: float = 1.0 - clampf(cooldown / total, 0.0, 1.0)
	_grenade_progress.value = ready_ratio
	var is_ready: bool = cooldown <= 0.0
	if is_ready != _grenade_ready_visual:
		_grenade_ready_visual = is_ready
		var style: StyleBoxFlat = _grenade_bar_fill_ready if is_ready else _grenade_bar_fill_charging
		if style != null:
			_grenade_progress.add_theme_stylebox_override("fill", style)


## Кнопка рывка: подпись с обратным отсчётом перезарядки (3.0 с) и полоса прогресса.
func _refresh_dash_button() -> void:
	if _dash_button == null:
		return
	var player: Player = _resolve_player()
	if player == null:
		_dash_button.disabled = true
		_dash_button.text = DASH_BUTTON_TEXT
		_refresh_dash_progress(0.0)
		return
	var cooldown: float = player.get_dash_cooldown_left()
	_dash_button.disabled = cooldown > 0.0 or player.is_dead
	if cooldown > 0.0:
		_dash_button.text = DASH_BUTTON_COOLDOWN_TEXT % cooldown
	else:
		_dash_button.text = DASH_BUTTON_TEXT
	_refresh_dash_progress(cooldown)


## Полоса перезарядки рывка: янтарная во время перезарядки, зелёная — когда готов.
func _refresh_dash_progress(cooldown: float) -> void:
	if _dash_progress == null:
		return
	var total: float = maxf(Player.DASH_COOLDOWN * float(GameManager.get_modifier("ability_cooldown_mult", 1.0)), 0.01)
	var ready_ratio: float = 1.0 - clampf(cooldown / total, 0.0, 1.0)
	_dash_progress.value = ready_ratio
	var is_ready: bool = cooldown <= 0.0
	if is_ready != _dash_ready_visual:
		_dash_ready_visual = is_ready
		var style: StyleBoxFlat = _grenade_bar_fill_ready if is_ready else _grenade_bar_fill_charging
		if style != null:
			_dash_progress.add_theme_stylebox_override("fill", style)


## Кнопка «Рывок»: активный рывок игрока (try_dash).
func _on_dash_pressed() -> void:
	var player: Player = _resolve_player()
	if player != null:
		player.try_dash()


# --- Оружие героя и окно прокачки героя ------------------------------------

## Обновляет подписи/цвета кнопок оружия: активное — золотое с «•», купленное —
## обычное, не купленное — с ценой (красноватое, если ресурсов не хватает).
func _refresh_weapon_buttons() -> void:
	if _weapon_buttons.is_empty():
		return
	var active_id: String = GameManager.get_active_weapon()
	for i in _weapon_buttons.size():
		var weapon_id: String = GameManager.WEAPON_IDS[i]
		var button: Button = _weapon_buttons[i]
		var title: String = str(GameManager.WEAPON_TITLES.get(weapon_id, weapon_id))
		var text: String = "%d %s" % [i + 1, title]
		var color: Color = WEAPON_COLOR_OWNED
		if weapon_id == active_id:
			text = "• %s" % text
			color = WEAPON_COLOR_ACTIVE
		elif not GameManager.is_weapon_owned(weapon_id):
			var cost: Dictionary = GameManager.get_weapon_cost(weapon_id)
			text = "%s (%dд/%dл)" % [text, int(cost["wood"]), int(cost["scrap"])]
			if not GameManager.has_resources(int(cost["wood"]), int(cost["scrap"])):
				color = WEAPON_COLOR_UNAFFORDABLE
		if button.text != text:
			button.text = text
		button.add_theme_color_override("font_color", color)


## Обновляет строки окна героя: уровень, цену следующего уровня, доступность.
func _refresh_hero_panel() -> void:
	for row in _hero_rows:
		var upgrade_id: String = str(row.get("id", ""))
		var level_label: Label = row.get("level", null) as Label
		var buy_button: Button = row.get("buy", null) as Button
		if level_label == null or buy_button == null:
			continue
		var lvl: int = GameManager.get_hero_upgrade_level(upgrade_id)
		var level_text: String = "Ур. %d/%d" % [lvl, GameManager.HERO_UPGRADE_MAX_LEVEL]
		if level_label.text != level_text:
			level_label.text = level_text
		if GameManager.is_hero_upgrade_maxed(upgrade_id):
			if buy_button.text != "МАКС":
				buy_button.text = "МАКС"
			buy_button.disabled = true
			continue
		var cost: Dictionary = GameManager.get_hero_upgrade_cost(upgrade_id)
		var cost_text: String = "%dд/%dл" % [int(cost["wood"]), int(cost["scrap"])]
		if buy_button.text != cost_text:
			buy_button.text = cost_text
		buy_button.disabled = not GameManager.has_resources(int(cost["wood"]), int(cost["scrap"]))


func _on_weapon_button_pressed(weapon_id: String) -> void:
	_try_select_weapon(weapon_id)


## Покупка/выбор оружия: при первой покупке звучит короткий «динь».
func _try_select_weapon(weapon_id: String) -> void:
	var was_owned: bool = GameManager.is_weapon_owned(weapon_id)
	if GameManager.select_weapon(weapon_id) and not was_owned:
		SoundManager.play("gear", -10.0, 0.05)
	_refresh_weapon_buttons()


## Клавиши 1/2/3: индекс оружия в GameManager.WEAPON_IDS или -1.
func _weapon_index_from_key(event: InputEventKey) -> int:
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	if code == KEY_1:
		return 0
	if code == KEY_2:
		return 1
	if code == KEY_3:
		return 2
	return -1


func _select_weapon_by_index(index: int) -> void:
	if index < 0 or index >= GameManager.WEAPON_IDS.size():
		return
	_try_select_weapon(GameManager.WEAPON_IDS[index])


## Колесо мыши: переключает только уже купленное оружие (по кругу).
func _cycle_weapon(step: int) -> void:
	var ids: Array[String] = GameManager.WEAPON_IDS
	var count: int = ids.size()
	if count <= 0:
		return
	var current: int = ids.find(GameManager.get_active_weapon())
	if current < 0:
		current = 0
	var next: int = current
	for _i in count:
		next = (next + step + count) % count
		if GameManager.is_weapon_owned(ids[next]):
			GameManager.select_weapon(ids[next])
			_refresh_weapon_buttons()
			return


## Клавиша B (латиница, физическая) или И (русская раскладка) — окно «Герой».
func _is_hero_panel_key(event: InputEventKey) -> bool:
	var code: int = int(event.keycode)
	var physical: int = int(event.physical_keycode)
	return (code == KEY_B or physical == KEY_B or code == RU_KEY_I_UPPER or code == RU_KEY_I_LOWER)


func _on_hero_button_pressed() -> void:
	if _hero_panel_open:
		_close_hero_panel()
	else:
		_open_hero_panel()


## Открывает окно прокачки героя и ставит игру на паузу (как окно паузы).
func _open_hero_panel() -> void:
	if _hero_panel_open or _is_external_blocking_ui_open():
		return
	_hero_panel_open = true
	if _hero_panel != null:
		_hero_panel.visible = true
	_reset_joystick()
	_refresh_hero_panel()
	get_tree().paused = true
	YandexSDK.gameplay_stop()


## Закрывает окно героя и снимает паузу (если окно паузы не открыто поверх).
func _close_hero_panel() -> void:
	if not _hero_panel_open:
		return
	_hero_panel_open = false
	if _hero_panel != null:
		_hero_panel.visible = false
	if not _pause_open and not _is_external_blocking_ui_open():
		get_tree().paused = false
		YandexSDK.gameplay_start()


## Покупка улучшения героя: списание дерева/лома, звук покупки и пересчёт строк.
func _on_hero_upgrade_pressed(upgrade_id: String) -> void:
	if GameManager.buy_hero_upgrade(upgrade_id):
		SoundManager.play("gear", -10.0, 0.05)
	_refresh_hero_panel()


# --- Обработчики данных и кнопок ------------------------------------------

func _on_resources_changed(wood: int, scrap: int) -> void:
	_wood_label.text = "Дерево: %d" % wood
	_scrap_label.text = "Лом: %d" % scrap


func _on_gears_changed(gears: int) -> void:
	_gears_label.text = "Шестерёнки: %d" % gears


func _on_time_updated(time_left: float, phase: String) -> void:
	_timer_label.text = "%ds" % int(ceil(time_left))
	_phase_label.add_theme_color_override("font_color", _phase_color(phase))


func _on_phase_started(wave: int) -> void:
	var phase_name: String = DayNightManager.get_phase_name()
	# Новый день после волны wave означает, что волна (wave - 1) успешно пережита.
	if phase_name == DayNightManager.PHASE_DAY_NAME and wave > 1:
		GameManager.record_best_wave(wave - 1)
	# Кнопка досрочного старта видна только днём (DAY) и исчезает в DUSK/NIGHT.
	if _start_wave_button != null:
		_start_wave_button.visible = phase_name == DayNightManager.PHASE_DAY_NAME
	var display_name: String = phase_name
	match phase_name:
		"DAY":
			display_name = "ДЕНЬ"
		"DUSK":
			display_name = "СУМЕРКИ"
		"NIGHT":
			display_name = "НОЧЬ"
	_phase_label.text = "%s · Волна %d" % [display_name, DayNightManager.current_wave]
	# Ночь началась с модификатором (с 3-й волны) — показываем плашку-предупреждение.
	# DayNightManager выбирает модификатор до отправки night_started, поэтому он уже активен.
	if phase_name == DayNightManager.PHASE_NIGHT_NAME:
		var modifier: String = DayNightManager.get_night_modifier()
		if modifier != DayNightManager.NIGHT_MODIFIER_NONE:
			_show_modifier_banner(modifier)


## --- Погода (Пакет 4) -------------------------------------------------------

## Создаёт нижний слой погоды (Control на весь экран) и обе группы эффектов.
## Слой PAUSABLE: на паузе (реклама/сворачивание вкладки) дождь и туман замирают.
func _build_weather_layer() -> void:
	if _weather_layer != null:
		return
	_weather_layer = Control.new()
	_weather_layer.name = "WeatherLayer"
	_weather_layer.anchor_left = 0.0
	_weather_layer.anchor_top = 0.0
	_weather_layer.anchor_right = 1.0
	_weather_layer.anchor_bottom = 1.0
	_weather_layer.offset_left = 0.0
	_weather_layer.offset_top = 0.0
	_weather_layer.offset_right = 0.0
	_weather_layer.offset_bottom = 0.0
	_weather_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weather_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_weather_layer)
	_build_rain_weather()
	_build_fog_weather()


## Группа «Ночной дождь»: синее затемнение + CPUParticles2D с косыми каплями.
func _build_rain_weather() -> void:
	_rain_group = Control.new()
	_rain_group.name = "NightRain"
	_rain_group.anchor_left = 0.0
	_rain_group.anchor_top = 0.0
	_rain_group.anchor_right = 1.0
	_rain_group.anchor_bottom = 1.0
	_rain_group.offset_left = 0.0
	_rain_group.offset_top = 0.0
	_rain_group.offset_right = 0.0
	_rain_group.offset_bottom = 0.0
	_rain_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_group.visible = false
	_rain_group.modulate.a = 0.0
	_weather_layer.add_child(_rain_group)

	# Лёгкое приглушённое синее освещение поверх мира.
	_rain_tint = ColorRect.new()
	_rain_tint.name = "RainBlueTint"
	_rain_tint.color = WEATHER_RAIN_TINT_COLOR
	_rain_tint.anchor_left = 0.0
	_rain_tint.anchor_top = 0.0
	_rain_tint.anchor_right = 1.0
	_rain_tint.anchor_bottom = 1.0
	_rain_tint.offset_left = 0.0
	_rain_tint.offset_top = 0.0
	_rain_tint.offset_right = 0.0
	_rain_tint.offset_bottom = 0.0
	_rain_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_group.add_child(_rain_tint)

	# Капли: прямоугольная область эмиссии на всю ширину экрана над верхним краем.
	_rain_particles = CPUParticles2D.new()
	_rain_particles.name = "RainDrops"
	_rain_particles.texture = _make_rain_drop_texture()
	_rain_particles.amount = WEATHER_RAIN_AMOUNT
	_rain_particles.lifetime = WEATHER_RAIN_LIFETIME
	_rain_particles.preprocess = WEATHER_RAIN_PREPROCESS
	_rain_particles.one_shot = false
	_rain_particles.emitting = false
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(600.0, 4.0)
	_rain_particles.direction = WEATHER_RAIN_DIRECTION.normalized()
	_rain_particles.spread = WEATHER_RAIN_SPREAD_DEG
	_rain_particles.gravity = WEATHER_RAIN_GRAVITY
	_rain_particles.initial_velocity_min = WEATHER_RAIN_SPEED_MIN
	_rain_particles.initial_velocity_max = WEATHER_RAIN_SPEED_MAX
	# Текстура капли вертикальная — доворачиваем её по направлению полёта.
	var slant_angle: float = WEATHER_RAIN_DIRECTION.angle() - PI * 0.5
	_rain_particles.angle_min = slant_angle
	_rain_particles.angle_max = slant_angle
	_rain_particles.scale_amount_min = WEATHER_RAIN_SCALE_MIN
	_rain_particles.scale_amount_max = WEATHER_RAIN_SCALE_MAX
	_rain_particles.color = WEATHER_RAIN_COLOR
	_rain_group.add_child(_rain_particles)
	_update_rain_bounds()


## Текстура капли: вертикальный градиент (прозрачный хвост -> яркий кончик).
func _make_rain_drop_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 1.0))
	gradient.add_point(0.45, Color(1.0, 1.0, 1.0, 0.55))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = WEATHER_RAIN_DROP_WIDTH
	texture.height = WEATHER_RAIN_DROP_HEIGHT
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	return texture


## Подгоняет область эмиссии дождя под текущий размер экрана.
func _update_rain_bounds() -> void:
	if _rain_particles == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_rain_particles.position = Vector2(vp.x * 0.5, -WEATHER_RAIN_SPAWN_ABOVE)
	_rain_particles.emission_rect_extents = Vector2(vp.x * 0.6, 4.0)


## Группа «Утренний туман»: виньетка у краёв + 4 плывущие полосы тумана.
func _build_fog_weather() -> void:
	_fog_group = Control.new()
	_fog_group.name = "MorningFog"
	_fog_group.anchor_left = 0.0
	_fog_group.anchor_top = 0.0
	_fog_group.anchor_right = 1.0
	_fog_group.anchor_bottom = 1.0
	_fog_group.offset_left = 0.0
	_fog_group.offset_top = 0.0
	_fog_group.offset_right = 0.0
	_fog_group.offset_bottom = 0.0
	_fog_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_group.visible = false
	_fog_group.modulate.a = 0.0
	_weather_layer.add_child(_fog_group)

	# Мягкая виньетка: прозрачный центр -> светлый туман по краям экрана.
	_fog_edge = TextureRect.new()
	_fog_edge.name = "FogEdgeVignette"
	_fog_edge.texture = _make_fog_edge_texture()
	_fog_edge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fog_edge.stretch_mode = TextureRect.STRETCH_SCALE
	_fog_edge.anchor_left = 0.0
	_fog_edge.anchor_top = 0.0
	_fog_edge.anchor_right = 1.0
	_fog_edge.anchor_bottom = 1.0
	_fog_edge.offset_left = 0.0
	_fog_edge.offset_top = 0.0
	_fog_edge.offset_right = 0.0
	_fog_edge.offset_bottom = 0.0
	_fog_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fog_group.add_child(_fog_edge)

	# Полосы тумана: 0 — верх, 1 — низ (плывут по X), 2 — лево, 3 — право (по Y).
	_fog_bands.clear()
	_make_fog_band(0.0, 0.0, 1.0, 0.32, true, WEATHER_FOG_BAND_ALPHA, 0.0)
	_make_fog_band(0.0, 0.68, 1.0, 1.0, true, 0.0, WEATHER_FOG_BAND_ALPHA)
	_make_fog_band(0.0, 0.0, 0.24, 1.0, false, WEATHER_FOG_BAND_ALPHA, 0.0)
	_make_fog_band(0.76, 0.0, 1.0, 1.0, false, 0.0, WEATHER_FOG_BAND_ALPHA)


## Одна полоса тумана: TextureRect с линейным градиентом прозрачности и
## небольшим «вылетом» за края экрана (overscan), чтобы при дрейфе не было щелей.
func _make_fog_band(
	anchor_left: float, anchor_top: float, anchor_right: float, anchor_bottom: float,
	vertical: bool, start_alpha: float, end_alpha: float) -> TextureRect:
	var band: TextureRect = TextureRect.new()
	band.name = "FogBand"
	band.texture = _make_fog_fade_texture(vertical, start_alpha, end_alpha)
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.anchor_left = anchor_left
	band.anchor_top = anchor_top
	band.anchor_right = anchor_right
	band.anchor_bottom = anchor_bottom
	band.offset_left = -WEATHER_FOG_BAND_OVERSCAN
	band.offset_top = -WEATHER_FOG_BAND_OVERSCAN
	band.offset_right = WEATHER_FOG_BAND_OVERSCAN
	band.offset_bottom = WEATHER_FOG_BAND_OVERSCAN
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.modulate.a = 0.85
	_fog_group.add_child(band)
	_fog_bands.append(band)
	return band


## Радиальная текстура виньетки тумана (прозрачный центр -> светлые края).
func _make_fog_edge_texture() -> GradientTexture2D:
	var c: Color = WEATHER_FOG_COLOR
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(c.r, c.g, c.b, 0.0))
	gradient.set_color(1, Color(c.r, c.g, c.b, WEATHER_FOG_EDGE_MAX_ALPHA))
	gradient.add_point(0.5, Color(c.r, c.g, c.b, 0.0))
	gradient.add_point(0.8, Color(c.r, c.g, c.b, WEATHER_FOG_EDGE_MAX_ALPHA * 0.55))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = WEATHER_FOG_TEXTURE_SIZE
	texture.height = WEATHER_FOG_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Линейная текстура полосы тумана: вертикальный или горизонтальный градиент
## прозрачности от start_alpha к end_alpha.
func _make_fog_fade_texture(vertical: bool, start_alpha: float, end_alpha: float) -> GradientTexture2D:
	var c: Color = WEATHER_FOG_COLOR
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(c.r, c.g, c.b, start_alpha))
	gradient.set_color(1, Color(c.r, c.g, c.b, end_alpha))
	gradient.add_point(0.5, Color(c.r, c.g, c.b, (start_alpha + end_alpha) * 0.5))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = WEATHER_FOG_TEXTURE_SIZE
	texture.height = WEATHER_FOG_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_LINEAR
	if vertical:
		texture.fill_from = Vector2(0.5, 0.0)
		texture.fill_to = Vector2(0.5, 1.0)
	else:
		texture.fill_from = Vector2(0.0, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Сигнал DayNightManager.weather_changed: переключаем группу дождя/тумана.
func _on_weather_changed(weather: String) -> void:
	_apply_weather(weather)


## Включает/выключает нужную погоду с плавным появлением/затуханием (Tween).
func _apply_weather(weather: String) -> void:
	if _weather_layer == null:
		return
	_weather_active = weather
	var show_rain: bool = weather == DayNightManager.WEATHER_NIGHT_RAIN
	var show_fog: bool = weather == DayNightManager.WEATHER_MORNING_FOG
	if _rain_particles != null:
		if show_rain:
			_update_rain_bounds()
			_rain_particles.emitting = true
		else:
			# Прекращаем эмиссию сразу: уже выпущенные капли долетают и гаснут.
			_rain_particles.emitting = false
	_fade_weather_group(_rain_group, show_rain)
	_fade_weather_group(_fog_group, show_fog)


## Плавно проявляет (alpha -> 1) или скрывает (alpha -> 0) группу погоды.
func _fade_weather_group(group: Control, show_group: bool) -> void:
	if group == null:
		return
	if show_group:
		group.visible = true
	var old_tween: Tween = _weather_tweens.get(group, null) as Tween
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	var tween: Tween = create_tween()
	tween.tween_property(group, "modulate:a", 1.0 if show_group else 0.0, WEATHER_FADE_TIME)
	if not show_group:
		tween.tween_callback(group.hide)
	_weather_tweens[group] = tween


## Покадровое обновление погоды: подгонка дождя под размер экрана и дрейф тумана.
func _refresh_weather(delta: float) -> void:
	if _weather_layer == null or _weather_active.is_empty():
		return
	_weather_time += delta
	if _weather_active == DayNightManager.WEATHER_NIGHT_RAIN:
		_update_rain_bounds()
	elif _weather_active == DayNightManager.WEATHER_MORNING_FOG:
		_refresh_fog_drift()


## Медленный дрейф полос тумана (sin) и «дыхание» их прозрачности.
func _refresh_fog_drift() -> void:
	for i in _fog_bands.size():
		var band: TextureRect = _fog_bands[i]
		if band == null or not is_instance_valid(band):
			continue
		var phase: float = float(i) * 1.7
		var drift: float = sin(_weather_time * WEATHER_FOG_DRIFT_SPEED + phase)
		band.modulate.a = 0.8 + 0.2 * sin(_weather_time * WEATHER_FOG_BREATHE_SPEED + phase * 0.7)
		var shift: float = drift * WEATHER_FOG_DRIFT_AMPLITUDE
		if i < 2:
			# Верхняя и нижняя полосы плывут по горизонтали.
			band.offset_left = -WEATHER_FOG_BAND_OVERSCAN + shift
			band.offset_right = WEATHER_FOG_BAND_OVERSCAN + shift
		else:
			# Боковые полосы плывут по вертикали.
			band.offset_top = -WEATHER_FOG_BAND_OVERSCAN + shift
			band.offset_bottom = WEATHER_FOG_BAND_OVERSCAN + shift


func _phase_color(phase: String) -> Color:
	match phase:
		DayNightManager.PHASE_DUSK_NAME:
			return PHASE_COLOR_DUSK
		DayNightManager.PHASE_NIGHT_NAME:
			return PHASE_COLOR_NIGHT
		_:
			return PHASE_COLOR_DAY


func _on_campfire_hp_changed(current_hp: int, max_hp: int) -> void:
	_hp_bar.max_value = float(maxi(max_hp, 1))
	_hp_bar.value = float(current_hp)
	_campfire_hp_ratio = clampf(float(current_hp) / float(maxi(max_hp, 1)), 0.0, 1.0)
	_campfire_destroyed = false


## Костёр получил урон: запускаем плавную красную вспышку рамки по краям экрана.
func _on_campfire_damaged(_amount: int) -> void:
	_flash_damage_edge()


func _on_campfire_destroyed() -> void:
	_hp_bar.value = 0.0
	_campfire_hp_ratio = 0.0
	_campfire_destroyed = true
	if _danger_edge_tween != null and _danger_edge_tween.is_valid():
		_danger_edge_tween.kill()
	_hide_damage_edge()


func _on_grenade_pressed() -> void:
	var player: Player = get_tree().get_first_node_in_group(PLAYER_GROUP) as Player
	if player != null:
		player.throw_grenade()


func _on_start_wave_pressed() -> void:
	if DayNightManager.get_phase_name() != DayNightManager.PHASE_DAY_NAME:
		return
	# skip_to_night() вернёт true только при досрочном старте из фазы DAY.
	if DayNightManager.skip_to_night():
		GameManager.add_resource(GameManager.RES_GEARS, EARLY_WAVE_GEAR_REWARD)


func _on_ad_pressed() -> void:
	if _supply_ad_cooldown_left > 0.0:
		return
	# Перезарядка стартует в момент запроса рекламы (защита от спама нажатиями).
	_supply_ad_cooldown_left = SUPPLY_AD_COOLDOWN
	_refresh_supply_ad_button(0.0)
	if supply_ad_requested.get_connections().is_empty():
		grant_supply_reward()
	else:
		supply_ad_requested.emit()


## Награда за рекламу (вызывать после успешного показа рекламы из SDK).
func grant_supply_reward() -> void:
	GameManager.add_resource(GameManager.RES_WOOD, get_supply_ad_wood_reward())
	GameManager.add_resource(GameManager.RES_SCRAP, SUPPLY_AD_SCRAP)


## Дерево за рекламу припасов: 25 + 5 * current_wave.
func get_supply_ad_wood_reward() -> int:
	return SUPPLY_AD_WOOD_BASE + SUPPLY_AD_WOOD_PER_WAVE * DayNightManager.current_wave


## Кнопка рекламы: обратный отсчёт перезарядки прямо в тексте, блокировка нажатий.
func _refresh_supply_ad_button(delta: float) -> void:
	if _ad_button == null:
		return
	if _supply_ad_cooldown_left > 0.0:
		_supply_ad_cooldown_left = maxf(_supply_ad_cooldown_left - delta, 0.0)
	var on_cooldown: bool = _supply_ad_cooldown_left > 0.0
	_ad_button.disabled = on_cooldown
	if on_cooldown:
		_ad_button.text = AD_BUTTON_COOLDOWN_TEXT % int(ceil(_supply_ad_cooldown_left))
	else:
		_ad_button.text = AD_BUTTON_TEXT
