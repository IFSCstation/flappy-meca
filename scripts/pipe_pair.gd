extends Node2D

signal scored
signal hit

@export var speed: float = 220.0

const PIPE_2_HEAD := preload("res://sprites/Pipes/Pipe-2/Head.png")
const PIPE_2_SHAFT := preload("res://sprites/Pipes/Pipe-2/Shaft.png")

@onready var top_pipe: Area2D = $TopPipe
@onready var bottom_pipe: Area2D = $BottomPipe
@onready var score_area: Area2D = $ScoreArea
@onready var top_shaft: Sprite2D = $TopPipe/Shaft
@onready var top_head: Sprite2D = $TopPipe/Head
@onready var bottom_shaft: Sprite2D = $BottomPipe/Shaft
@onready var bottom_head: Sprite2D = $BottomPipe/Head

func _ready() -> void:
	top_pipe.body_entered.connect(_on_pipe_body_entered)
	bottom_pipe.body_entered.connect(_on_pipe_body_entered)
	score_area.body_entered.connect(_on_score_body_entered)

func _physics_process(delta: float) -> void:
	position.x -= speed * delta
	if position.x < -200:
		queue_free()

func _on_pipe_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		emit_signal("hit")

func _on_score_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		emit_signal("scored")
		# Disable so it only scores once
		score_area.set_deferred("monitoring", false)

func set_pipe_variant(variant: int) -> void:
	if variant == 2:
		_apply_textures(PIPE_2_HEAD, PIPE_2_SHAFT)

func _apply_textures(head_tex: Texture2D, shaft_tex: Texture2D) -> void:
	top_head.texture = head_tex
	bottom_head.texture = head_tex
	top_shaft.texture = shaft_tex
	bottom_shaft.texture = shaft_tex

