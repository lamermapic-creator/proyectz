extends Resource
## Cada elemento contiene posición mundial y especie. El giro y escala se
## derivan de una segunda semilla para evitar almacenar matrices completas.
@export var puntos := PackedVector3Array()
@export var tipos := PackedByteArray()
