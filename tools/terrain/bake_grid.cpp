// GatherPath Forever: turns walking meshes into the small walking grids the
// addon reads (Terrain/Map<id>.lua).
//
// Input: the mmaps folder that TrinityCore's mmaps_generator writes
// (<map>.mmap and <map>_<x>_<y>.mmtile). Only Detour (zlib licence) is used
// to read them; nothing else of TrinityCore is linked.
//
// The world is cut into cells of TILE/64 yards (about 8.3), lined up with
// the game's map tiles. Each cell gets the walking surface at its middle
// (the highest one, of the big connected pieces of the mesh only, so roofs
// and closed rooms are left out) and, for its neighbours east, south,
// south-east and south-west, whether a walk along the mesh gets from one
// middle to the other. A cliff has no mesh between top and bottom, so its
// cells are not linked.
//
// Cell code, one character of B64 per cell:
//   1 link east, 2 link south, 4 link south-east, 8 link south-west,
//   16 water (swimming), 32 steep ground
// Each map tile is a string of 64 x 64 codes, row by row (north to south,
// west to east), with runs of 4 to 67 written as '!' <count - 4> <code> and
// longer runs as '#' <count - 4 as two B64 characters, high first> <code>.
//
// Build:  g++ -O2 -std=c++17 -o bake_grid bake_grid.cpp
//           $TC/dep/recastnavigation/Detour/Source/*.cpp
//           -I$TC/dep/recastnavigation/Detour/Include
// Run:    bake_grid <mmaps folder> <map id> <output.lua> [min piece yd2]

#include "DetourNavMesh.h"
#include "DetourNavMeshQuery.h"
#include "DetourCommon.h"
#include "DetourAlloc.h"

#include <cfloat>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <dirent.h>
#include <string>
#include <unordered_map>
#include <vector>
#include <algorithm>

static const uint32_t MMAP_MAGIC = 0x4d4d4150; // 'MMAP'
static const float TILE = 1600.0f / 3.0f;       // yards in a map tile
static const int CELLS = 64;                    // cells across a tile
static const float CELL = TILE / CELLS;
static const float ORIGIN = 32.0f * TILE;       // world (0,0) is the middle of the 64 x 64 tiles

// TrinityCore's area ids (MMapDefines.h NavArea)
static const int AREA_GROUND = 11, AREA_STEEP = 10, AREA_WATER = 9, AREA_MAGMA = 8;

struct NavMeshHeader { uint32_t magic, version; dtNavMeshParams params; uint32_t offmesh; };
struct TileHeader { uint32_t magic, dtVersion, mmapVersion, size; char liquids; char pad[3]; };

static const char* B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

struct Cell { dtPolyRef ref = 0; float pos[3]; unsigned char area = 0; unsigned char code = 0; };

static std::unordered_map<int64_t, Cell> cells;
static int64_t Key(int cx, int cy) { return (int64_t)cx * 1000000 + cy; }

// Union-find over polygons, to find the big connected pieces of the mesh
static std::vector<int> parent;
static int Find(int i) { while (parent[i] != i) { parent[i] = parent[parent[i]]; i = parent[i]; } return i; }
static void Union(int a, int b) { a = Find(a); b = Find(b); if (a != b) parent[a] = b; }

int main(int argc, char** argv)
{
    if (argc < 4) { fprintf(stderr, "usage: bake_grid <mmaps dir> <map id> <out.lua> [min piece yd2]\n"); return 1; }
    std::string dir = argv[1];
    int mapId = atoi(argv[2]);
    float minPiece = argc > 4 ? (float)atof(argv[4]) : 20000.0f;

    char name[64];
    snprintf(name, sizeof(name), "/%04d.mmap", mapId);
    FILE* f = fopen((dir + name).c_str(), "rb");
    if (!f) { fprintf(stderr, "no %s\n", (dir + name).c_str()); return 1; }
    NavMeshHeader nh;
    if (fread(&nh, sizeof(nh), 1, f) != 1 || nh.magic != MMAP_MAGIC) { fprintf(stderr, "bad .mmap\n"); return 1; }
    fclose(f);

    dtNavMesh* mesh = dtAllocNavMesh();
    if (dtStatusFailed(mesh->init(&nh.params))) { fprintf(stderr, "navmesh init failed\n"); return 1; }

    char prefix[16];
    snprintf(prefix, sizeof(prefix), "%04d_", mapId);
    DIR* d = opendir(dir.c_str());
    if (!d) { fprintf(stderr, "can't open %s\n", dir.c_str()); return 1; }
    int loaded = 0;
    while (dirent* e = readdir(d))
    {
        std::string fn = e->d_name;
        if (fn.compare(0, 5, prefix) != 0 || fn.size() < 7 || fn.substr(fn.size() - 7) != ".mmtile") continue;
        FILE* t = fopen((dir + "/" + fn).c_str(), "rb");
        if (!t) continue;
        TileHeader th;
        if (fread(&th, sizeof(th), 1, t) == 1 && th.magic == MMAP_MAGIC && th.dtVersion == (uint32_t)DT_NAVMESH_VERSION)
        {
            unsigned char* data = (unsigned char*)dtAlloc(th.size, DT_ALLOC_PERM);
            if (fread(data, th.size, 1, t) == 1 && dtStatusSucceed(mesh->addTile(data, th.size, DT_TILE_FREE_DATA, 0, nullptr)))
                loaded++;
            else
                dtFree(data);
        }
        fclose(t);
    }
    closedir(d);
    fprintf(stderr, "map %d: %d tiles loaded\n", mapId, loaded);
    if (!loaded) return 1;

    // Number every polygon and join the linked ones
    const dtNavMesh* cm = mesh;
    std::unordered_map<dtPolyRef, int> index;
    std::vector<float> polyArea;
    for (int ti = 0; ti < mesh->getMaxTiles(); ++ti)
    {
        const dtMeshTile* tile = cm->getTile(ti);
        if (!tile || !tile->header) continue;
        dtPolyRef base = mesh->getPolyRefBase(tile);
        for (int pi = 0; pi < tile->header->polyCount; ++pi)
        {
            const dtPoly* p = &tile->polys[pi];
            float a = 0;
            for (int k = 2; k < p->vertCount; ++k)
                a += dtTriArea2D(&tile->verts[p->verts[0] * 3], &tile->verts[p->verts[k - 1] * 3], &tile->verts[p->verts[k] * 3]);
            index[base | (dtPolyRef)pi] = (int)polyArea.size();
            polyArea.push_back(std::fabs(a));
        }
    }
    parent.resize(polyArea.size());
    for (size_t i = 0; i < parent.size(); ++i) parent[i] = (int)i;
    for (int ti = 0; ti < mesh->getMaxTiles(); ++ti)
    {
        const dtMeshTile* tile = cm->getTile(ti);
        if (!tile || !tile->header) continue;
        dtPolyRef base = mesh->getPolyRefBase(tile);
        for (int pi = 0; pi < tile->header->polyCount; ++pi)
        {
            const dtPoly* p = &tile->polys[pi];
            int me = index[base | (dtPolyRef)pi];
            for (unsigned int l = p->firstLink; l != DT_NULL_LINK; l = tile->links[l].next)
            {
                auto it = index.find(tile->links[l].ref);
                if (it != index.end()) Union(me, it->second);
            }
        }
    }
    std::vector<float> pieceArea(polyArea.size(), 0.0f);
    for (size_t i = 0; i < polyArea.size(); ++i) pieceArea[Find((int)i)] += polyArea[i];
    auto Big = [&](dtPolyRef r) { auto it = index.find(r); return it != index.end() && pieceArea[Find(it->second)] >= minPiece; };

    dtNavMeshQuery* query = dtAllocNavMeshQuery();
    query->init(mesh, 65535);
    dtQueryFilter filter;
    filter.setIncludeFlags(0xFFFF);
    filter.setExcludeFlags(0);

    // The surface at the middle of every cell
    int surfaced = 0;
    for (int ti = 0; ti < mesh->getMaxTiles(); ++ti)
    {
        const dtMeshTile* tile = cm->getTile(ti);
        if (!tile || !tile->header) continue;
        const float* bmin = tile->header->bmin;
        const float* bmax = tile->header->bmax;
        // recast x = world y (west), recast z = world x (north); cells count east (cx) and south (cy)
        int cx0 = (int)std::floor((ORIGIN - bmax[0]) / CELL), cx1 = (int)std::floor((ORIGIN - bmin[0]) / CELL);
        int cy0 = (int)std::floor((ORIGIN - bmax[2]) / CELL), cy1 = (int)std::floor((ORIGIN - bmin[2]) / CELL);
        float ymid = (bmin[1] + bmax[1]) * 0.5f;
        float half[3] = { CELL * 0.45f, (bmax[1] - bmin[1]) * 0.5f + 10.0f, CELL * 0.45f };
        for (int cy = cy0; cy <= cy1; ++cy)
            for (int cx = cx0; cx <= cx1; ++cx)
            {
                float c[3] = { ORIGIN - (cx + 0.5f) * CELL, ymid, ORIGIN - (cy + 0.5f) * CELL };
                dtPolyRef polys[64];
                int n = 0;
                query->queryPolygons(c, half, &filter, polys, &n, 64);
                if (cx < 0 || cy < 0 || cx >= 64 * CELLS || cy >= 64 * CELLS) continue;
                Cell& cell = cells[Key(cx, cy)];
                for (int k = 0; k < n; ++k)
                {
                    if (!Big(polys[k])) continue;
                    const dtMeshTile* pt; const dtPoly* pp;
                    if (dtStatusFailed(cm->getTileAndPolyByRef(polys[k], &pt, &pp))) continue;
                    if (pp->getType() != DT_POLYTYPE_GROUND || pp->getArea() == AREA_MAGMA) continue;
                    float q[3]; bool over = false;
                    if (dtStatusFailed(query->closestPointOnPoly(polys[k], c, q, &over)) || !over) continue;
                    if (!cell.ref || q[1] > cell.pos[1])
                    {
                        cell.ref = polys[k];
                        dtVcopy(cell.pos, q);
                        cell.area = pp->getArea();
                    }
                }
                if (cell.ref) surfaced++;
            }
    }
    fprintf(stderr, "map %d: %d walkable cells\n", mapId, surfaced);

    // Links to the neighbours east, south, south-east and south-west
    static const int DX[4] = { 1, 0, 1, -1 }, DY[4] = { 0, 1, 1, 1 };
    dtPolyRef path[256];
    int links = 0;
    for (auto& kv : cells)
    {
        Cell& a = kv.second;
        if (!a.ref) continue;
        int cx = (int)(kv.first / 1000000), cy = (int)(kv.first % 1000000); // both 0..4095
        for (int dir = 0; dir < 4; ++dir)
        {
            auto it = cells.find(Key(cx + DX[dir], cy + DY[dir]));
            if (it == cells.end() || !it->second.ref) continue;
            Cell& b = it->second;
            float t = 0, normal[3];
            int count = 0;
            if (dtStatusFailed(query->raycast(a.ref, a.pos, b.pos, &filter, &t, normal, path, &count, 256))) continue;
            if (t < 1.0f || count == 0) continue; // something in the way
            dtPolyRef end = path[count - 1];
            bool ok = end == b.ref;
            if (!ok)
            {
                float h = 0;
                ok = dtStatusSucceed(query->getPolyHeight(end, b.pos, &h)) && std::fabs(h - b.pos[1]) <= 2.5f;
            }
            if (ok) { a.code |= (unsigned char)(1 << dir); links++; }
        }
        if (a.area == AREA_WATER) a.code |= 16;
        if (a.area == AREA_STEEP) a.code |= 32;
    }
    fprintf(stderr, "map %d: %d links\n", mapId, links);

    // One string per map tile
    std::unordered_map<int64_t, std::string> tiles;
    std::vector<int64_t> order;
    for (auto& kv : cells)
    {
        if (!kv.second.code) continue;
        int cx = (int)(kv.first / 1000000), cy = (int)(kv.first % 1000000);
        int64_t tk = Key(cx / CELLS, cy / CELLS);
        if (!tiles.count(tk)) { tiles[tk] = ""; order.push_back(tk); }
    }
    std::sort(order.begin(), order.end());
    FILE* out = fopen(argv[3], "wb");
    if (!out) { fprintf(stderr, "can't write %s\n", argv[3]); return 1; }
    fprintf(out, "-- Walking grid of map %d, made by tools/terrain/bake_grid.cpp. Do not edit.\n", mapId);
    fprintf(out, "local _, ns = ...\nns.TerrainData = ns.TerrainData or {}\nns.TerrainData[%d] = { cells = %d, tile = %.6f, tiles = {\n", mapId, CELLS, TILE);
    size_t bytes = 0;
    for (int64_t tk : order)
    {
        int tx = (int)(tk / 1000000), ty = (int)(tk % 1000000);
        std::string raw;
        raw.reserve(CELLS * CELLS);
        for (int y = 0; y < CELLS; ++y)
            for (int x = 0; x < CELLS; ++x)
            {
                auto it = cells.find(Key(tx * CELLS + x, ty * CELLS + y));
                raw += B64[it == cells.end() ? 0 : it->second.code];
            }
        std::string enc;
        for (size_t i = 0; i < raw.size();)
        {
            size_t j = i;
            while (j < raw.size() && raw[j] == raw[i]) ++j;
            size_t run = j - i;
            if (run >= 68) { enc += '#'; enc += B64[(run - 4) / 64]; enc += B64[(run - 4) % 64]; enc += raw[i]; }
            else if (run >= 4) { enc += '!'; enc += B64[run - 4]; enc += raw[i]; }
            else enc.append(raw, i, run);
            i = j;
        }
        bytes += enc.size();
        fprintf(out, "[\"%d_%d\"]=\"%s\",\n", tx, ty, enc.c_str());
    }
    fprintf(out, "} }\n");
    fclose(out);
    fprintf(stderr, "map %d: %zu tiles, %zu bytes of grid\n", mapId, order.size(), bytes);
    return 0;
}
