# ECO — Terror psicológico 3D (Godot 4.7)

Un juego corto de terror psicológico en primera persona, **100% generado por código**:
sin assets binarios, todo (geometría, laberinto, luces, sonido) se crea al ejecutar.

## Cómo jugarlo

1. Abre **Godot 4.7** (funciona también en 4.4+ de la serie 4).
2. **Import** → selecciona la carpeta `eco/` (la que contiene `project.godot`).
3. Pulsa **F5** (Play).

## Historia

Estás en una casa que ya no es tu casa. Alguien —o algo— comparte el espacio contigo:
**La Figura** sólo existe donde no la miras. Recupera las **3 voces** (notas perdidas)
para abrir la puerta roja... si tu mente aguanta.

## Mecánicas

| Mecánica | Detalle |
|---|---|
| **Cordura** | Baja en la oscuridad y mirando a La Figura; sube bajo lámparas encendidas y leyendo notas. A 0, pierdes. |
| **La Figura** | Aparece en tu rango periférico. Si la miras directo se **congela** y drena tu cordura: sostenle la mirada y desaparece... con penalización. Con cordura baja te **persigue atravesando paredes**. Si te toca, fin. |
| **Linterna (F)** | Batería limitada. Parpadea cuando Ella está cerca. Encuentra **baterías** verdes por el laberinto. |
| **Lámparas** | Estar bajo una lámpara encendida regenera cordura. Algunas fallan. |
| **Aliento (Shift)** | Correr consume stamina; se regenera al caminar. |
| **Sonido procedural** | Dron, susurros, latidos y pasos generados por síntesis en `scripts/audio_gen.gd` (volumen y tono reaccionan a tu cordura). |

## Controles

- **WASD** — moverse
- **Ratón** — mirar
- **Shift** — correr
- **F** — linterna
- **E** — interactuar / cerrar nota
- **Esc** — liberar el ratón

## Estructura

```
eco/
├── project.godot            # Config del proyecto (Godot 4.7, autoload Game)
├── icon.svg
├── scenes/
│   └── main.tscn            # Escena raíz (el resto se construye por código)
└── scripts/
    ├── game_manager.gd      # Autoload: cordura, notas, entrada, fin de partida
    ├── main.gd              # Laberinto procedural, luces, pickups, eventos
    ├── player.gd            # Movimiento FPS, linterna, interacción, cordura
    ├── entity.gd            # La Figura: LURKING → FROZEN → HUNTING
    ├── hud.gd               # Viñeta de cordura (shader), notas, pantallas
    ├── flicker_light.gd     # Lámparas con parpadeo orgánico
    └── audio_gen.gd         # Síntesis WAV en runtime (dron, susurros, latido)
```

## Ideas para iterar

- Fases de La Figura según cordura (aparecer en fotos, en espejos).
- Habitaciones con un solo evento scripteado cada una (guía al jugador).
- Guardar la mejor partida / tiempo de supervivencia.
- Modo "linterna muerta": sólo lámparas del laberinto.
