extends Node3D

const TRACK_RADIUS_X := 34.0
const TRACK_RADIUS_Z := 22.0
const TRACK_WIDTH := 10.0
const CAR_COLORS := [Color(0.95,0.28,0.12), Color(0.12,0.55,0.95), Color(0.95,0.75,0.12), Color(0.22,0.8,0.42), Color(0.65,0.35,0.9), Color(0.9,0.9,0.9)]
var cars: Array[Node3D] = []
var progress := 0.0
var race_running := false
var camera_yaw := 0.0
var camera_pitch := -0.75
var camera_distance := 72.0
var dragging := false
var last_touch := Vector2.ZERO
var status_label: Label
var lap_label: Label
var camera: Camera3D
var race_time := 0.0

func _ready() -> void:
    _make_world()
    _make_track()
    _make_cars()
    _make_camera()
    _make_ui()
    _update_camera()

func _make_world() -> void:
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.sky = Sky.new()
    e.sky.sky_material = ProceduralSkyMaterial.new()
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.7,0.76,0.84)
    e.ambient_light_energy = 0.7
    e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.environment = e
    add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48,-35,0)
    sun.light_energy = 1.4
    sun.shadow_enabled = true
    add_child(sun)
    var ground := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(180,140)
    ground.mesh = plane
    var gm := StandardMaterial3D.new()
    gm.albedo_color = Color(0.13,0.34,0.19)
    ground.material_override = gm
    ground.position.y = -0.25
    add_child(ground)

func _make_track() -> void:
    var road := MeshInstance3D.new()
    road.mesh = _ring_mesh(TRACK_RADIUS_X, TRACK_RADIUS_Z, TRACK_WIDTH, 160, 0.02)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.13,0.15,0.17)
    mat.roughness = 0.95
    road.material_override = mat
    add_child(road)
    var inner := _ring_mesh(TRACK_RADIUS_X-TRACK_WIDTH/2-1.0, TRACK_RADIUS_Z-TRACK_WIDTH/2-1.0, 0.5, 160, 0.06)
    var curb := MeshInstance3D.new()
    curb.mesh = inner
    var cm := StandardMaterial3D.new()
    cm.albedo_color = Color(0.85,0.85,0.82)
    curb.material_override = cm
    add_child(curb)
    _make_kerbs(TRACK_RADIUS_X, TRACK_RADIUS_Z)
    _make_barriers()
    _make_grandstands()

func _ring_mesh(rx: float, rz: float, width: float, segments: int, y: float) -> ArrayMesh:
    var verts := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()
    for i in range(segments+1):
        var a := TAU*float(i)/segments
        var center := Vector3(cos(a)*rx, y, sin(a)*rz)
        var side := Vector3(cos(a),0,sin(a))
        var p1 := center-side*width/2
        var p2 := center+side*width/2
        verts.append(p1); verts.append(p2)
        normals.append(Vector3.UP); normals.append(Vector3.UP)
        uvs.append(Vector2(float(i)/segments,0)); uvs.append(Vector2(float(i)/segments,1))
        if i < segments:
            var k := i*2
            indices.append_array(PackedInt32Array([k,k+2,k+1,k+1,k+2,k+3]))
    var arrays := []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX]=verts
    arrays[Mesh.ARRAY_NORMAL]=normals
    arrays[Mesh.ARRAY_TEX_UV]=uvs
    arrays[Mesh.ARRAY_INDEX]=indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    return mesh

func _make_kerbs(rx: float, rz: float) -> void:
    for i in range(64):
        var a := TAU*float(i)/64
        var curb := MeshInstance3D.new()
        var box := BoxMesh.new()
        box.size = Vector3(3.2,0.18,0.85)
        curb.mesh = box
        var m := StandardMaterial3D.new()
        m.albedo_color = Color(0.9,0.9,0.86) if i%2==0 else Color(0.85,0.12,0.1)
        curb.material_override = m
        curb.position = Vector3(cos(a)*(rx+TRACK_WIDTH/2+0.5),0.12,sin(a)*(rz+TRACK_WIDTH/2+0.5))
        curb.rotation.y = -a
        add_child(curb)

func _make_barriers() -> void:
    for side in [-1.0,1.0]:
        for i in range(80):
            var a := TAU*float(i)/80
            var b := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(3.0,1.1,0.45)
            b.mesh = mesh
            var m := StandardMaterial3D.new()
            m.albedo_color = Color(0.78,0.81,0.84)
            b.material_override = m
            var rx := TRACK_RADIUS_X+side*(TRACK_WIDTH/2+2.2)
            var rz := TRACK_RADIUS_Z+side*(TRACK_WIDTH/2+2.2)
            b.position = Vector3(cos(a)*rx,0.55,sin(a)*rz)
            b.rotation.y = -a
            add_child(b)

func _make_grandstands() -> void:
    for i in range(3):
        var stand := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(17,4+i*0.8,7)
        stand.mesh = mesh
        var m := StandardMaterial3D.new()
        m.albedo_color = [Color(0.18,0.22,0.28),Color(0.22,0.26,0.33),Color(0.28,0.3,0.36)][i]
        stand.material_override = m
        stand.position = Vector3(-5,2+i*0.4,-37-i*2)
        add_child(stand)
        for j in range(5):
            var stripe := MeshInstance3D.new()
            var sm := BoxMesh.new()
            sm.size = Vector3(16,0.12,0.12)
            stripe.mesh = sm
            var s_mat := StandardMaterial3D.new()
            s_mat.albedo_color = Color(0.9,0.62,0.12)
            stripe.material_override=s_mat
            stripe.position=Vector3(-5,0.8+j*0.65,-40-i*2)
            add_child(stripe)

func _make_cars() -> void:
    for i in range(6):
        var car := Node3D.new()
        add_child(car)
        var body := MeshInstance3D.new()
        var bm := BoxMesh.new()
        bm.size = Vector3(2.2,0.65,4.2)
        body.mesh = bm
        var paint := StandardMaterial3D.new()
        paint.albedo_color = CAR_COLORS[i]
        paint.metallic = 0.25
        paint.roughness = 0.35
        body.material_override = paint
        body.position.y=0.65
        car.add_child(body)
        var cockpit := MeshInstance3D.new()
        var cb := BoxMesh.new()
        cb.size=Vector3(1.45,0.45,1.7)
        cockpit.mesh=cb
        var glass:=StandardMaterial3D.new()
        glass.albedo_color=Color(0.06,0.12,0.17)
        glass.metallic=0.4
        cockpit.material_override=glass
        cockpit.position=Vector3(0,1.15,-0.15)
        car.add_child(cockpit)
        for x in [-1.15,1.15]:
            for z in [-1.25,1.25]:
                var wheel:=MeshInstance3D.new()
                var wm:=CylinderMesh.new()
                wm.top_radius=0.42;wm.bottom_radius=0.42;wm.height=0.28
                wheel.mesh=wm
                wheel.rotation.z=PI/2
                wheel.position=Vector3(x,0.42,z)
                var rubber:=StandardMaterial3D.new()
                rubber.albedo_color=Color(0.025,0.025,0.03)
                wheel.material_override=rubber
                car.add_child(wheel)
        cars.append(car)
    _place_cars()

func _place_cars() -> void:
    for i in range(cars.size()):
        var a := -PI/2 + float(i)*0.085
        var rx := TRACK_RADIUS_X
        var rz := TRACK_RADIUS_Z
        cars[i].position=Vector3(cos(a)*rx,0,sin(a)*rz)
        cars[i].rotation.y=-a

func _make_camera() -> void:
    camera=Camera3D.new()
    camera.current=true
    add_child(camera)

func _update_camera() -> void:
    if not camera:return
    var target:=Vector3.ZERO
    if cars.size()>0:target=cars[0].position*0.25
    var offset:=Vector3(sin(camera_yaw)*cos(camera_pitch),-sin(camera_pitch),cos(camera_yaw)*cos(camera_pitch))*camera_distance
    camera.position=target+offset
    camera.look_at(target,Vector3.UP)

func _make_ui() -> void:
    var layer:=CanvasLayer.new()
    add_child(layer)
    var panel:=PanelContainer.new()
    panel.position=Vector2(18,16)
    panel.custom_minimum_size=Vector2(310,90)
    layer.add_child(panel)
    var v:=VBoxContainer.new()
    panel.add_child(v)
    var title:=Label.new()
    title.text="BACKSEAT RACING MOBILE  •  3D PROTOTYPE"
    title.add_theme_font_size_override("font_size",16)
    v.add_child(title)
    lap_label=Label.new()
    lap_label.text="Квалификация: готовность к старту"
    v.add_child(lap_label)
    status_label=Label.new()
    status_label.text="6 машин • тестовая трасса"
    v.add_child(status_label)
    var controls:=HBoxContainer.new()
    controls.position=Vector2(18,120)
    layer.add_child(controls)
    var start:=Button.new()
    start.text="СТАРТ / ПАУЗА"
    start.pressed.connect(_toggle_race)
    controls.add_child(start)
    var reset:=Button.new()
    reset.text="СБРОС"
    reset.pressed.connect(_reset_race)
    controls.add_child(reset)
    var hint:=Label.new()
    hint.text="  Камера: перетаскивание • Zoom: колесо / pinch"
    hint.position=Vector2(18,165)
    layer.add_child(hint)

func _toggle_race() -> void:
    race_running=not race_running
    status_label.text="Гонка идёт" if race_running else "Пауза"

func _reset_race() -> void:
    race_running=false
    race_time=0
    progress=0
    _place_cars()
    lap_label.text="Квалификация: готовность к старту"
    status_label.text="Гонка сброшена"
    _update_camera()

func _process(delta: float) -> void:
    if race_running:
        race_time+=delta
        progress+=delta*0.055
        for i in range(cars.size()):
            var a:float=-PI/2+progress+float(i)*0.085+float(i)*0.012*sin(race_time*0.8+i)
            cars[i].position=Vector3(cos(a)*TRACK_RADIUS_X,0,sin(a)*TRACK_RADIUS_Z)
            cars[i].rotation.y=-a
        lap_label.text="Время: %05.1f сек  •  Круг: 1/3" % race_time
        if progress>=TAU*3:
            race_running=false
            status_label.text="Финиш! Демонстрационный заезд завершён."
    _update_camera()

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        dragging=event.pressed
        last_touch=event.position
    elif event is InputEventScreenDrag and dragging:
        var d:=event.position-last_touch
        last_touch=event.position
        camera_yaw-=d.x*0.008
        camera_pitch=clamp(camera_pitch+d.y*0.006,-1.35,-0.12)
    elif event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_WHEEL_UP:camera_distance=max(32.0,camera_distance-4)
        if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:camera_distance=min(115.0,camera_distance+4)
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        camera_yaw-=event.relative.x*0.008
        camera_pitch=clamp(camera_pitch+event.relative.y*0.006,-1.35,-0.12)
