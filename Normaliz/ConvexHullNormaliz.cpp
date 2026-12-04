/*
 * ConvexHullNormaliz - a Wolfram LibraryLink extension over the
 * C++ API of libnormaliz.
 *
 * Exposes:
 *   NormalizInnerNormals[points] -> normals of the support hyperplanes
 *   (facets) of the convex hull of the integer points, as an integer
 *   2D array.
 *
 */
#include "WolframLibrary.h"
#include "libnormaliz/libnormaliz.h"
#include <vector>

EXTERN_C DLLEXPORT mint WolframLibrary_getVersion() { return WolframLibraryVersion; }
EXTERN_C DLLEXPORT int WolframLibrary_initialize(WolframLibraryData libData) { return LIBRARY_NO_ERROR; }
EXTERN_C DLLEXPORT void WolframLibrary_uninitialize(WolframLibraryData libData) {}

EXTERN_C DLLEXPORT int NormalizInnerNormals(WolframLibraryData libData, mint Argc, MArgument *Args, MArgument Res) {
    if (Argc != 1) return LIBRARY_FUNCTION_ERROR;
    MTensor in = MArgument_getMTensor(Args[0]);
    if (libData->MTensor_getType(in) != MType_Integer || libData->MTensor_getRank(in) != 2)
        return LIBRARY_TYPE_ERROR;

    mint const* dims = libData->MTensor_getDimensions(in);
    mint n = dims[0], d = dims[1];
    if (n == 0) return LIBRARY_FUNCTION_ERROR;
    mint* inData = libData->MTensor_getIntegerData(in);

    std::vector<std::vector<long long>> pts(n, std::vector<long long>(d));
    for (mint i = 0; i < n; i++)
        for (mint j = 0; j < d; j++)
            pts[i][j] = inData[i * d + j];

    try {
        libnormaliz::Cone<long long> cone(libnormaliz::InputType::polytope, pts);
        cone.compute(libnormaliz::ConeProperty::SupportHyperplanes);
        const auto& hp = cone.getSupportHyperplanes();

        mint outDims[2] = {static_cast<mint>(hp.size()), d};
        MTensor out;
        if (libData->MTensor_new(MType_Integer, 2, outDims, &out)) return LIBRARY_FUNCTION_ERROR;

        mint* outData = libData->MTensor_getIntegerData(out);
        for (mint i = 0; i < hp.size(); i++)
            for (mint j = 0; j < d; j++)
                outData[i * d + j] = hp[i][j];

        MArgument_setMTensor(Res, out);
    } catch (libnormaliz::NormalizException const&) {
        return LIBRARY_FUNCTION_ERROR;
    }
    return LIBRARY_NO_ERROR;
}
