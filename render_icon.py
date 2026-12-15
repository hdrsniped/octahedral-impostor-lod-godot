import numpy as np
from PIL import Image

WIDTH = 512
HEIGHT = 512

# Coordinate grids normalized to [-1, 1]
x = np.linspace(-1.3, 1.3, WIDTH)
y = np.linspace(1.3, -1.3, HEIGHT)
xx, yy = np.meshgrid(x, y)

# Camera ray: origin (0, 0, 3.0), direction normalized
ro = np.array([0.0, 0.0, 3.0])
rd_x = xx
rd_y = yy
rd_z = -1.8 # Perspective depth
norm = np.sqrt(rd_x**2 + rd_y**2 + rd_z**2)
rd_x /= norm
rd_y /= norm
rd_z /= norm

# Background: dark sleek Blender viewport gradient
dist_center = np.sqrt(xx**2 + yy**2)
bg_r = np.clip(32 - 12 * dist_center, 18, 38)
bg_g = np.clip(38 - 14 * dist_center, 22, 44)
bg_b = np.clip(48 - 16 * dist_center, 28, 56)

img = np.zeros((HEIGHT, WIDTH, 4), dtype=np.float32)
img[:, :, 0] = bg_r
img[:, :, 1] = bg_g
img[:, :, 2] = bg_b
img[:, :, 3] = 255.0

# 1. SPHERE (The white ball)
# Sphere center (0, -0.05, 0), radius R = 0.82
sc = np.array([0.0, -0.05, 0.0])
R = 0.82

# Ray-sphere intersection: |ro + t*rd - sc|^2 = R^2
oc_x = ro[0] - sc[0]
oc_y = ro[1] - sc[1]
oc_z = ro[2] - sc[2]

b = 2.0 * (rd_x * oc_x + rd_y * oc_y + rd_z * oc_z)
c = oc_x**2 + oc_y**2 + oc_z**2 - R**2
discriminant = b**2 - 4.0 * c

sphere_mask = discriminant >= 0
t_sphere = np.full((HEIGHT, WIDTH), 1e9, dtype=np.float32)
sqrt_disc = np.sqrt(np.maximum(discriminant, 0.0))
t0 = (-b - sqrt_disc) / 2.0
t_sphere[sphere_mask] = t0[sphere_mask]

# Sphere surface points and normals
p_sx = ro[0] + t_sphere * rd_x - sc[0]
p_sy = ro[1] + t_sphere * rd_y - sc[1]
p_sz = ro[2] + t_sphere * rd_z - sc[2]
n_sx = p_sx / R
n_sy = p_sy / R
n_sz = p_sz / R

# Lighting setup (Blender 3-point studio lighting)
# Key light (warm, top-left)
l1 = np.array([-0.55, 0.75, 0.65])
l1 /= np.linalg.norm(l1)
dot1 = np.maximum(0.0, n_sx * l1[0] + n_sy * l1[1] + n_sz * l1[2])

# Fill light (cool, right)
l2 = np.array([0.7, -0.2, 0.5])
l2 /= np.linalg.norm(l2)
dot2 = np.maximum(0.0, n_sx * l2[0] + n_sy * l2[1] + n_sz * l2[2])

# Rim light (back-top-right)
l3 = np.array([0.4, 0.6, -0.7])
l3 /= np.linalg.norm(l3)
view_x = -rd_x
view_y = -rd_y
view_z = -rd_z
rim = np.maximum(0.0, 1.0 - (n_sx * view_x + n_sy * view_y + n_sz * view_z))
rim = np.power(rim, 3.5) * 0.45

# Specular highlight
half_x = l1[0] + view_x
half_y = l1[1] + view_y
half_z = l1[2] + view_z
h_norm = np.sqrt(half_x**2 + half_y**2 + half_z**2)
half_x /= h_norm
half_y /= h_norm
half_z /= h_norm
spec = np.power(np.maximum(0.0, n_sx * half_x + n_sy * half_y + n_sz * half_z), 24.0) * 0.35

# Ambient occlusion curvature
ao = 0.25 + 0.75 * np.clip((n_sy + 1.0) * 0.5, 0.0, 1.0)

# Clay white shading
sphere_light = (0.15 + 0.75 * dot1 + 0.20 * dot2 + spec + rim) * ao
sphere_r = np.clip(sphere_light * 245.0, 0, 255)
sphere_g = np.clip(sphere_light * 248.0, 0, 255)
sphere_b = np.clip(sphere_light * 252.0, 0, 255)

# 2. PLANE (A camera-facing card cutting or placed on the sphere)
# Plane is a flat square card tilted slightly around Y and X axis:
# Center (0.1, 0.0, 0.15), size half_w=0.75, half_h=0.75
plane_center = np.array([0.15, -0.02, 0.25])
plane_norm = np.array([-0.25, 0.15, 0.95])
plane_norm /= np.linalg.norm(plane_norm)

# Ray-plane intersection: (p - plane_center) . plane_norm = 0
denom = rd_x * plane_norm[0] + rd_y * plane_norm[1] + rd_z * plane_norm[2]
t_plane = np.full((HEIGHT, WIDTH), 1e9, dtype=np.float32)
valid_plane = np.abs(denom) > 1e-4

t_p = ((plane_center[0] - ro[0]) * plane_norm[0] +
       (plane_center[1] - ro[1]) * plane_norm[1] +
       (plane_center[2] - ro[2]) * plane_norm[2]) / np.where(valid_plane, denom, 1.0)

# Local coords on the plane
p_px = ro[0] + t_p * rd_x - plane_center[0]
p_py = ro[1] + t_p * rd_y - plane_center[1]
p_pz = ro[2] + t_p * rd_z - plane_center[2]

# Basis for plane:
u_axis = np.array([plane_norm[2], 0, -plane_norm[0]])
u_axis /= np.linalg.norm(u_axis)
v_axis = np.cross(plane_norm, u_axis)

u_coord = p_px * u_axis[0] + p_py * u_axis[1] + p_pz * u_axis[2]
v_coord = p_px * v_axis[0] + p_py * v_axis[1] + p_pz * v_axis[2]

plane_half = 0.72
in_card = valid_plane & (np.abs(u_coord) <= plane_half) & (np.abs(v_coord) <= plane_half) & (t_p > 0)
t_plane[in_card] = t_p[in_card]

# Card styling:
# Border wireframe (Blender orange / gold highlight)
border_dist = np.minimum(plane_half - np.abs(u_coord), plane_half - np.abs(v_coord))
is_border = in_card & (border_dist < 0.035)

# Diagonal or inner subtle grid lines (impostor quad visual)
grid_line = in_card & ((np.abs(u_coord) < 0.012) | (np.abs(v_coord) < 0.012))

# Card surface: slightly translucent glass/card look with lighting
p_dot1 = np.maximum(0.0, plane_norm[0] * l1[0] + plane_norm[1] * l1[1] + plane_norm[2] * l1[2])
card_lighting = 0.35 + 0.65 * p_dot1

# Card color:
card_r = np.where(is_border, 245.0, np.where(grid_line, 230.0, 210.0 * card_lighting))
card_g = np.where(is_border, 160.0, np.where(grid_line, 200.0, 220.0 * card_lighting))
card_b = np.where(is_border, 60.0,  np.where(grid_line, 140.0, 240.0 * card_lighting))
card_alpha = np.where(is_border, 0.95, np.where(grid_line, 0.7, 0.45))

# Composite Scene:
# Both objects exist. Depth test determines front/back!
# If plane is in front: blend plane over sphere or background
# If sphere is in front: sphere covers plane

for r in range(HEIGHT):
    for c in range(WIDTH):
        tp = t_plane[r, c]
        ts = t_sphere[r, c]
        
        has_s = sphere_mask[r, c]
        has_p = in_card[r, c]
        
        if has_s and has_p:
            if tp < ts: # plane in front of sphere
                alpha = card_alpha[r, c]
                img[r, c, 0] = card_r[r, c] * alpha + sphere_r[r, c] * (1.0 - alpha)
                img[r, c, 1] = card_g[r, c] * alpha + sphere_g[r, c] * (1.0 - alpha)
                img[r, c, 2] = card_b[r, c] * alpha + sphere_b[r, c] * (1.0 - alpha)
            else: # sphere in front of plane
                img[r, c, 0] = sphere_r[r, c]
                img[r, c, 1] = sphere_g[r, c]
                img[r, c, 2] = sphere_b[r, c]
        elif has_s:
            img[r, c, 0] = sphere_r[r, c]
            img[r, c, 1] = sphere_g[r, c]
            img[r, c, 2] = sphere_b[r, c]
        elif has_p:
            alpha = card_alpha[r, c]
            img[r, c, 0] = card_r[r, c] * alpha + img[r, c, 0] * (1.0 - alpha)
            img[r, c, 1] = card_g[r, c] * alpha + img[r, c, 1] * (1.0 - alpha)
            img[r, c, 2] = card_b[r, c] * alpha + img[r, c, 2] * (1.0 - alpha)

# Save
out = Image.fromarray(np.uint8(np.clip(img, 0, 255)))
out.save("icon_blender_ball.png")
print("Successfully generated icon_blender_ball.png (512x512)!")
