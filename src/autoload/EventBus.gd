extends Node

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
