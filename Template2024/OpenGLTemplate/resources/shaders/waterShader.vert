#version 400 core
uint seed=1;
float random() {
    seed = seed * 22695477u + 1u;
    return float((seed >> 16) & 0x7fffu) / 32768.0;
}

// Structure for matrices
uniform struct Matrices
{
	mat4 projMatrix;
	mat4 modelViewMatrix; 
	mat3 normalMatrix;
	mat4 inverseViewMatrix;
} matrices;

// Structure holding light information:  its position as well as ambient, diffuse, and specular colours
struct LightInfo
{
	vec4 position;
	vec3 La;
	vec3 Ld;
	vec3 Ls;
};

// Structure holding material information:  its ambient, diffuse, and specular colours, and shininess
struct MaterialInfo
{
	vec3 Ma;
	vec3 Md;
	vec3 Ms;
	float shininess;
};
vec3 tangentVec;
vec3 binormalVec;
vec3 normalVec;
// Lights and materials passed in as uniform variables from client programme
uniform LightInfo light1; 
uniform MaterialInfo material1; 
uniform float t;
// Layout of vertex attributes in VBO
layout (location = 0) in vec3 inPosition;
layout (location = 1) in vec2 inCoord;
layout (location = 2) in vec3 inNormal;

// Vertex colour output to fragment shader -- using Gouraud (interpolated) shading
out vec3 vColour;// Colour computed using reflectance model
out vec2 vTexCoord;	// Texture coordinate
out vec3 reflected;
out vec3 eyeN;
out vec4 eyeP;
out vec3 worldPosition;	// used for skybox
// This function implements the Phong shading model
// The code is based on the OpenGL 4.0 Shading Language Cookbook, Chapter 2, pp. 62 - 63, with a few tweaks. 
// Please see Chapter 2 of the book for a detailed discussion.
out vec3 p ;

vec3 PhongModel(vec4 eyePosition, vec3 eyeNorm)
{
	vec3 s = normalize(vec3(light1.position - eyePosition));
	vec3 v = normalize(eyePosition.xyz);
	vec3 h = normalize(v + s);
	vec3 n = eyeNorm;
	vec3 ambientColour = light1.La * material1.Ma;
	float fDiffuseIntensity = max(dot(s, n),0);
	vec3 diffuseColour = material1.Md * fDiffuseIntensity;
	vec3 specularColour = vec3(0.0);
	float fSpecularIntensity=0;
	vec3 fresnel=vec3(pow((1-dot(v,n))/2,50));
	
	if(fDiffuseIntensity>0)
		fSpecularIntensity =  pow(max(dot(h, n), 0.0), material1.shininess);
	specularColour = light1.Ls* fSpecularIntensity*material1.Ms;
	
	return diffuseColour+specularColour+ambientColour+fresnel;
	// 

}


vec3 UpdatePosition(vec3 p)
{
    vec2 planeVec = vec2(p.x, p.z);

    // Fixed seed: every vertex shares the same wave directions.
    // Per-vertex variation comes only from planeVec.
    seed = 1u;

    // ---------------- tunable knobs ----------------
    const float HEIGHT     = 10.0;   // base wave height
    const float SPEED      = 0.002;  // raise for faster motion
    const float CHOP       = 6.0;    // lateral push; lower if crests pinch into spikes
    const float SHARPNESS  = 1.0;    // exp peakiness; >1 = sharper crests
    const float GAIN       = 0.9;   // per-octave amplitude falloff (lower = smoother)
    const float FREQ_BASE  = 1.3;    // per-octave frequency growth
    const float SPEED_BASE = 1.2;    // high octaves travel faster
    const int   OCTAVES    = 30;
    const float TWO_PI     = 6.2831853;
    // -----------------------------------------------

    float amp      = 1.0;
    float tangent  = 0.0;   // accumulates dHeight/dx
    float binormal = 0.0;   // accumulates dHeight/dz

    for (int i = 0; i < OCTAVES; i++)
    {
        // draw a normalized value in [0,1), turn it into an angle, THEN take cos/sin.
        // never feed the raw integer seed into cos/sin.
        float r       = float((seed >> 16) & 0x7fffu) / 32768.0;  // [0,1)
        float a       = r * TWO_PI;                               // [0,2π)
        vec2  randVec = vec2(cos(a), sin(a));                     // shared direction this octave

        float freq  = 0.05 * pow(FREQ_BASE, float(i));
        float decay = SHARPNESS * pow(0.65, float(i));
        float angle = dot(planeVec, randVec) * freq
                    + t * SPEED * pow(SPEED_BASE, float(i));

        float wave  = exp(decay * (sin(angle) - 1.0));   // base e
        float dWave = decay * cos(angle) * wave;          // d(wave)/d(angle)

        p.y      += amp * HEIGHT * wave;
        tangent  += amp * HEIGHT * dWave * randVec.x * freq;
        binormal += amp * HEIGHT * dWave * randVec.y * freq;

        amp *= GAIN;

        seed = seed * 22695477u + 1u;   // advance LCG (same progression every vertex)
    }

    // slope lives in the y component (xz is the ground plane)
    tangentVec  = vec3(1.0, tangent,  0.0);
    binormalVec = vec3(0.0, binormal, 1.0);
    normalVec   = normalize(cross(binormalVec, tangentVec)); // -> (-tangent, 1, -binormal)

    p.x += CHOP * tangent;
    p.z += CHOP * binormal;
    return p;
}
// This is the entry point into the vertex shader
void main()
{	

// Save the world position for rendering the skybox
	worldPosition = inPosition;
	p = inPosition;
	p=UpdatePosition(p);
	// Transform the vertex spatial position using 
	gl_Position = matrices.projMatrix * matrices.modelViewMatrix * vec4(p, 1.0f);
	
	// Get the vertex normal and vertex position in eye coordinates
	vec3 vEyeNorm = normalize(matrices.normalMatrix * normalVec);
	vec4 vEyePosition = matrices.modelViewMatrix * vec4(p, 1.0f);
	eyeN=vEyeNorm;
	eyeP=vEyePosition;
	// Apply the Phong model to compute the vertex colour
	vColour=PhongModel( vEyePosition, vEyeNorm);
	// Pass through the texture coordinate
	vTexCoord = inCoord;

	
} 
	