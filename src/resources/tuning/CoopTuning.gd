class_name CoopTuning
extends Resource
## Liczby gry we dwoje (docs/COOP.md).

@export_group("Shared screen")
## px miedzy graczami: dalej ekran sie dzieli, blizej laczy. Odstep miedzy progami, zeby nie migal.
@export var split_at := Vector2(250.0, 112.0)
@export var merge_at := Vector2(200.0, 84.0)
## Drugi gracz jest chlodniejszy w barwie, zeby dalo sie go odroznic.
@export var partner_tint := Color(0.78, 1.1, 2.1)

@export_group("LAN")
@export var port: int = 24690
@export var beacon_port: int = 24691
@export var beacon_s: float = 1.0
## s: gra znika z listy, gdy tak dlugo sie nie odzywa.
@export var beacon_forget_s: float = 3.5
## Ile razy na sekunde: poza postaci, zmiany stanu gry, pogoda, woda, kontrola terenu.
@export var pose_hz: float = 30.0
@export var state_hz: float = 10.0
@export var weather_hz: float = 2.0
@export var water_hz: float = 5.0
@export var terrain_check_hz: float = 2.0
## s: co tyle leci caly stan gry, nie tylko zmiany.
@export var full_state_s: float = 5.0
## s: o tyle postac kolegi jest opozniona, zeby ruch byl rowny mimo wahan sieci.
@export var puppet_delay_s: float = 0.08
## px: kolega dziala tylko w swoim zasiegu (gospodarz to sprawdza).
@export var reach_px: float = 64.0
