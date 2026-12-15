import bpy
import math

# Reset scene
bpy.ops.wm.read_factory_settings(use_empty=True)

scene = bpy.context.scene
scene.render.resolution_x = 1024
scene.render.resolution_y = 1024
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.engine = 'BLENDER_EEVEE'

# World background: exact Blender 3D viewport dark charcoal (#272a2f)
world = bpy.data.worlds.new("ViewportWorld")
scene.world = world
world.use_nodes = True
bg_node = world.node_tree.nodes.get("Background")
if bg_node:
    bg_node.inputs[0].default_value = (0.16, 0.17, 0.19, 1.0)
    bg_node.inputs[1].default_value = 1.0

# 1. Floor Grid (at z = -0.9, just beneath the sphere)
grid_z = -0.85
bpy.ops.mesh.primitive_plane_add(size=14.0, location=(0, 0, grid_z))
grid_floor = bpy.context.active_object
grid_floor.name = "GridFloor"

mat_floor = bpy.data.materials.new(name="FloorMat")
mat_floor.use_nodes = True
f_bsdf = mat_floor.node_tree.nodes.get("Principled BSDF")
if f_bsdf:
    f_bsdf.inputs['Base Color'].default_value = (0.14, 0.15, 0.17, 1.0)
    f_bsdf.inputs['Roughness'].default_value = 0.95
grid_floor.data.materials.append(mat_floor)

# Grid lines at interval 0.6
grid_mat = bpy.data.materials.new(name="GridLinesMat")
grid_mat.use_nodes = True
gm_em = grid_mat.node_tree.nodes.new('ShaderNodeEmission')
gm_em.inputs['Color'].default_value = (0.22, 0.23, 0.26, 1.0)
gm_em.inputs['Strength'].default_value = 1.2
grid_mat.node_tree.links.new(gm_em.outputs['Emission'], grid_mat.node_tree.nodes['Material Output'].inputs['Surface'])

for i in range(-5, 6):
    if i == 0:
        continue
    # Y-parallel line
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0035, depth=10.0, location=(i * 0.6, 0, grid_z + 0.001))
    c = bpy.context.active_object
    c.rotation_euler = (math.radians(90), 0, 0)
    c.data.materials.append(grid_mat)
    # X-parallel line
    bpy.ops.mesh.primitive_cylinder_add(radius=0.0035, depth=10.0, location=(0, i * 0.6, grid_z + 0.001))
    c = bpy.context.active_object
    c.rotation_euler = (0, math.radians(90), 0)
    c.data.materials.append(grid_mat)

# Green Y-axis line
bpy.ops.mesh.primitive_cylinder_add(radius=0.007, depth=12.0, location=(0, 0, grid_z + 0.003))
y_axis = bpy.context.active_object
y_axis.rotation_euler = (math.radians(90), 0, 0)
mat_green = bpy.data.materials.new(name="YAxisGreen")
mat_green.use_nodes = True
g_em = mat_green.node_tree.nodes.new('ShaderNodeEmission')
g_em.inputs['Color'].default_value = (0.28, 0.72, 0.28, 1.0)
g_em.inputs['Strength'].default_value = 2.2
mat_green.node_tree.links.new(g_em.outputs['Emission'], mat_green.node_tree.nodes['Material Output'].inputs['Surface'])
y_axis.data.materials.append(mat_green)

# Red X-axis line
bpy.ops.mesh.primitive_cylinder_add(radius=0.007, depth=12.0, location=(0, 0, grid_z + 0.003))
x_axis = bpy.context.active_object
x_axis.rotation_euler = (0, math.radians(90), 0)
mat_red = bpy.data.materials.new(name="XAxisRed")
mat_red.use_nodes = True
r_em = mat_red.node_tree.nodes.new('ShaderNodeEmission')
r_em.inputs['Color'].default_value = (0.90, 0.22, 0.22, 1.0)
r_em.inputs['Strength'].default_value = 2.2
mat_red.node_tree.links.new(r_em.outputs['Emission'], mat_red.node_tree.nodes['Material Output'].inputs['Surface'])
x_axis.data.materials.append(mat_red)

# 2. The White Ball (UV Sphere, radius 0.68)
ball_r = 0.68
bpy.ops.mesh.primitive_uv_sphere_add(radius=ball_r, location=(0, 0, 0), segments=64, ring_count=32)
sphere = bpy.context.active_object
sphere.name = "WhiteBall"
bpy.ops.object.shade_smooth()

subsurf = sphere.modifiers.new(name="Subdivision", type='SUBSURF')
subsurf.levels = 2

mat_sphere = bpy.data.materials.new(name="WhiteClay")
mat_sphere.use_nodes = True
s_bsdf = mat_sphere.node_tree.nodes.get("Principled BSDF")
if s_bsdf:
    s_bsdf.inputs['Base Color'].default_value = (1.0, 1.0, 1.0, 1.0) # Bright clean white
    s_bsdf.inputs['Roughness'].default_value = 0.2
sphere.data.materials.append(mat_sphere)

# 3. Real Blender Selected Plane (slicing through the ball)
plane_half = 1.35 # Extends beyond the ball

# Face: subtle translucent orange fill
bpy.ops.mesh.primitive_plane_add(size=plane_half * 2, location=(0, 0, 0))
plane_face = bpy.context.active_object
plane_face.name = "PlaneFace"

mat_pface = bpy.data.materials.new(name="PlaneFaceMat")
mat_pface.use_nodes = True
pf_bsdf = mat_pface.node_tree.nodes.get("Principled BSDF")
if pf_bsdf:
    # Iconic Blender selected plane fill
    pf_bsdf.inputs['Base Color'].default_value = (1.0, 0.50, 0.05, 1.0)
    pf_bsdf.inputs['Emission Color'].default_value = (1.0, 0.50, 0.05, 1.0)
    pf_bsdf.inputs['Emission Strength'].default_value = 0.25
    pf_bsdf.inputs['Alpha'].default_value = 0.12
    pf_bsdf.inputs['Roughness'].default_value = 0.2
plane_face.data.materials.append(mat_pface)

# Outer wireframe outline (Iconic bright Blender selection orange/yellow)
bpy.ops.mesh.primitive_plane_add(size=plane_half * 2, location=(0, 0, 0))
plane_wire = bpy.context.active_object
plane_wire.name = "PlaneWireframe"

mod_w = plane_wire.modifiers.new(name="Wireframe", type='WIREFRAME')
mod_w.thickness = 0.024
mod_w.use_replace = True

mat_pwire = bpy.data.materials.new(name="BlenderOrangeSelection")
mat_pwire.use_nodes = True
pw_nodes = mat_pwire.node_tree.nodes
pw_em = pw_nodes.new('ShaderNodeEmission')
# Vibrant selection color: #ff8500
pw_em.inputs['Color'].default_value = (1.0, 0.48, 0.02, 1.0)
pw_em.inputs['Strength'].default_value = 4.5
mat_pwire.node_tree.links.new(pw_em.outputs['Emission'], pw_nodes['Material Output'].inputs['Surface'])
plane_wire.data.materials.append(mat_pwire)

# 4. Camera: 3/4 perspective
dist = 4.5
elev = math.radians(18)
azim = math.radians(45)

cam_x = dist * math.cos(elev) * math.sin(azim)
cam_y = -dist * math.cos(elev) * math.cos(azim)
cam_z = dist * math.sin(elev)

bpy.ops.object.camera_add(location=(cam_x, cam_y, cam_z))
camera = bpy.context.active_object
camera.rotation_euler = (math.radians(90 - 18), 0, math.radians(45))
scene.camera = camera
camera.data.lens = 55

# 5. Studio Lighting
# Key light (stronger white light)
bpy.ops.object.light_add(type='POINT', radius=0.8, location=(3.2, -2.8, 3.8))
l_key = bpy.context.active_object
l_key.data.energy = 380.0
l_key.data.color = (1.0, 0.99, 0.98)

# Fill light
bpy.ops.object.light_add(type='POINT', radius=1.0, location=(-2.8, -2.2, 1.8))
l_fill = bpy.context.active_object
l_fill.data.energy = 140.0
l_fill.data.color = (0.85, 0.90, 1.0)

# Back rim light
bpy.ops.object.light_add(type='POINT', radius=0.5, location=(-1.5, 2.5, 3.0))
l_rim = bpy.context.active_object
l_rim.data.energy = 160.0
l_rim.data.color = (1.0, 1.0, 1.0)

# Render to file
out_path = r"c:\Users\somone\Documents\antigravity\zealous-bose\blender_real_icon.png"
scene.render.filepath = out_path
bpy.ops.render.render(write_still=True)
print("SUCCESSFULLY RENDERED FINAL BLENDER ICON!")
