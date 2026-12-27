Shader "SuPraStudio/EOE/PiezoliteResonance"
{
    Properties
    {
        _BaseMap ("Rock Albedo", 2D) = "white" {}
        _BaseColor ("Base Tint", Color) = (0.18, 0.20, 0.22, 1)
        _EmissionColor ("Piezolite Harmonic Color", Color) = (0.12, 0.78, 0.85, 1)
        _PulseFrequency ("Harmonic Frequency (Hz)", Range(0.1, 8.0)) = 1.6
        _PulseIntensity ("Pulse Intensity", Range(0.0, 4.0)) = 1.4
        _FresnelPower ("Subsurface Edge Power", Range(1.0, 8.0)) = 3.5
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        LOD 200

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS   : NORMAL;
                float2 uv         : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float2 uv          : TEXCOORD0;
                float3 normalWS    : TEXCOORD1;
                float3 viewDirWS   : TEXCOORD2;
                float3 posWS       : TEXCOORD3;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                half4 _BaseColor;
                half4 _EmissionColor;
                float _PulseFrequency;
                float _PulseIntensity;
                float _FresnelPower;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                VertexPositionInputs posInputs = GetVertexPositionInputs(IN.positionOS.xyz);
                VertexNormalInputs normInputs = GetVertexNormalInputs(IN.normalOS);

                OUT.positionHCS = posInputs.positionCS;
                OUT.posWS = posInputs.positionWS;
                OUT.normalWS = normalize(normInputs.normalWS);
                OUT.viewDirWS = normalize(GetWorldSpaceViewDir(posInputs.positionWS));
                OUT.uv = TRANSFORM_TEX(IN.uv, _BaseMap);
                return OUT;
            }

            half4 frag(Varyings IN) : SV_Target
            {
                half4 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, IN.uv) * _BaseColor;
                Light mainLight = GetMainLight();
                half ndotl = saturate(dot(IN.normalWS, mainLight.direction));
                half3 diffuse = tex.rgb * (mainLight.color * ndotl + half3(0.18, 0.20, 0.24));

                // Physically grounded rim fresnel + slow harmonic standing wave
                half fresnel = pow(1.0 - saturate(dot(IN.normalWS, IN.viewDirWS)), _FresnelPower);
                float wave = 0.5 + 0.5 * sin(_Time.y * _PulseFrequency + IN.posWS.y * 4.5);
                half3 emission = _EmissionColor.rgb * fresnel * wave * _PulseIntensity;

                return half4(diffuse + emission, 1.0);
            }
            ENDHLSL
        }
    }
}
