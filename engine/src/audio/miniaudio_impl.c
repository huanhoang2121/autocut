/* The single miniaudio implementation unit (BE-7). Only the low-level device
 * API is used: decoding, encoding, generators, resource manager, node graph and
 * high-level engine are compiled out. */
#define MINIAUDIO_IMPLEMENTATION
#define MA_NO_DECODING
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#include "miniaudio.h"
