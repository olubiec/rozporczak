extends Node

# ===== SPEC §17 contract: systems emit, FeelDirector listens. Names/args are binding. =====
# µg values are int tenths. Reasons/kinds are StringName.

# Brush (Claude). reason: &"quartz" &"felt_locked" &"belly_empty" &"self" &"no_support" &"shell"
signal brush_dug(pos: Vector2, mat: int, mass: float)
signal brush_piled(pos: Vector2, mat: int, mass: float)
signal brush_refused(pos: Vector2, reason: StringName)
## Gracz pcha i stoi; soft = to, co zawadza, da sie wykopac.
signal way_blocked(soft: bool)

# Water (Claude)
signal water_breach(pos: Vector2, volume: float)

# Algae (AG)
signal patch_bitten(patch_id: int, pos: Vector2, mass_left: int, cap: int)
signal patch_seedling_ready(patch_id: int, pos: Vector2)
signal patch_planted(patch_id: int, pos: Vector2)
signal patch_died(patch_id: int, pos: Vector2)

# Any system, refusals outside the brush
signal action_refused(pos: Vector2, reason: StringName)

# Day & weather (AG). phase: 0 morning, 1 day, 2 drying, 3 drought. kind: &"rain" &"dew" &"wind" &"drought"
signal day_phase_changed(day: int, phase: int)
signal weather_revealed(day: int, kind: StringName)

# Sleep (AG). report: costs, regrowth, died, saved
signal night_started(in_shelter: bool)
signal night_resolved(report: Dictionary)

# Economy (AG)
signal belly_changed(tenths: int, cap_tenths: int)
signal pantry_changed_ug(tenths: int, cap_tenths: int)

# Tuns & residents (AG)
signal tun_condition_met(tun_id: int)
signal source_unclogged(pos: Vector2)
signal tun_awakened(tun_id: int)
signal resident_slept(tun_id: int)
signal resident_woke(tun_id: int)

# ===== Legacy signals below: removed in AG-08 together with old code. =====

# Player & biology
signal hydration_changed(current: float, max_value: float)
signal player_state_changed(new_state_name: StringName)
signal player_gut_color_changed(tint: Color)
signal player_dehydrated()
signal curl_progress_changed(progress: float)

# Weather & timelapse
signal weather_phase_changed(phase: int) # 0: HUMID, 1: DRYING_WARNING, 2: DROUGHT
signal strata_changed(strata_name: StringName) # &"thicket", &"canopy"
signal timelapse_requested(exposure_level: int)
signal timelapse_finished(was_blown_away: bool, target_drop_position: Vector2)

# World, shelters & resources
signal inventory_updated(items: Dictionary)
signal belly_synced(slot: int, tint: Color) # brzuch gracza `slot` (dwoch graczy)
signal partner_told(what: StringName, args: Array) # to, co drugi gracz powiedzialby HUD
signal active_shelter_changed(shelter_position: Vector2)
signal shelter_sense_triggered(target_position: Vector2)
signal grow_cycle_completed()
signal interaction_prompt_changed(text: String)
signal rain_flood_triggered()
signal input_device_changed(device_type: int)

# Core loop: belly -> pantry -> molt -> eggs -> colony
signal food_eaten(food_id: StringName, belly_count: int, belly_capacity: int)
signal belly_full_bumped()
signal belly_lost(count: int)
signal belly_deposited(foods: Array)
signal pantry_changed(pantry: Dictionary)
signal molted(trait_id: StringName, level: int)
signal colony_changed(colony: int, eggs: int)
signal rain_counted(rains: int, hatched: int, gathered: Dictionary)
signal great_drought_started()
signal great_drought_resolved(result: Dictionary)
signal burrow_menu_requested()
signal float_text(world_pos: Vector2, text: String, color: Color)
signal camera_shake(amount: float, duration: float)
signal food_pinged(positions: Array)
