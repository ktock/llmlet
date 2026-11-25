BUILD_DIR ?= $(CURDIR)/build/
EMDAWNWEBGPU_DIR ?= $(CURDIR)/build/emdawnwebgpu_pkg

LLAMA_CPP_LIBS=$(BUILD_DIR)/src/libllama.a $(BUILD_DIR)/common/libllama-common.a $(BUILD_DIR)/common/libllama-common-base.a $(BUILD_DIR)/vendor/hash/libvendor-hash.a $(BUILD_DIR)/ggml/src/libggml.a $(BUILD_DIR)/ggml/src/libggml-base.a $(BUILD_DIR)/ggml/src/libggml-cpu.a $(BUILD_DIR)/ggml/src/ggml-webgpu/libggml-webgpu.a $(BUILD_DIR)/ggml/src/ggml-rpc/libggml-rpc.a

# -fwasm-exceptions: for llama.cpp's libraries too (otherwise exceptions thrown there can't be caught, and
# abort, e.g. chat templates' raise_exception() in llama.cpp's capability checks of the templates)
EMCC_COMMON_CFLAGS=-O3 -pthread -sMEMORY64=2 -msimd128 -sASSERTIONS=1 -fwasm-exceptions

llmlet-mod.js: $(LLAMA_CPP_LIBS) main.cpp libllmlet.js
	# STACK_SIZE: the default (64KB) is too small for llama.cpp (e.g. graph_reserve()) and overflows silently,
	# corrupting memory and causing random stalls. 8MB is the default main thread stack size on Linux.
	# -g2: keep function names. DWARF is disabled as binaryen fails to process it for this module
	em++ $(EMCC_COMMON_CFLAGS) -g2 -sPROXY_TO_PTHREAD -sJSPI -sFORCE_FILESYSTEM=1 -sEXPORT_ES6=1 -sEXPORTED_FUNCTIONS=_main,_emscripten_force_exit -sEXIT_RUNTIME=1 -sEXPORTED_RUNTIME_METHODS=FS,PThread,ENV,release_conn,TTY  -fwasm-exceptions -sALLOW_MEMORY_GROWTH=1 -sMAXIMUM_MEMORY=4GB -sMALLOC=mimalloc \
	-sSTACK_SIZE=8MB -sDEFAULT_PTHREAD_STACK_SIZE=2MB \
	-sINCOMING_MODULE_JS_API=ENVIRONMENT,arguments,locateFile,mainScriptUrlOrBlob,noExitRuntime,noInitialRun,onAbort,onExit,onRuntimeInitialized,postRun,preInit,preRun,print,printErr,stderr,stdin,stdout,thisProgram,wasm,instantiateWasm,monitorRunDependencies,setStatus \
	$(EMCC_LINK_EXTRA) \
	-o $(BUILD_DIR)/llmlet-mod.js \
	-I ./llama.cpp/ggml/include/ -I./llama.cpp/include/ -I./llama.cpp/common/ -I./llama.cpp/vendor/ \
	-L$(BUILD_DIR)/src/ -lllama \
	-L$(BUILD_DIR)/common/ -lllama-common -lllama-common-base \
	-L$(BUILD_DIR)/vendor/hash/ -lvendor-hash \
	-L$(BUILD_DIR)/ggml/src/ -lggml -lggml-base -lggml-cpu \
	-L$(BUILD_DIR)/ggml/src/ggml-webgpu/ -lggml-webgpu \
	-L$(BUILD_DIR)/ggml/src/ggml-rpc/ -lggml-rpc \
	-L./ -lllmlet.js \
	--use-port=$(EMDAWNWEBGPU_DIR)/emdawnwebgpu.port.py \
	./main.cpp

llama.cpp/build: export EMCC_CFLAGS = $(EMCC_COMMON_CFLAGS)

llama.cpp/build:
	cd ./llama.cpp && \
        emcmake cmake -B $(BUILD_DIR) -DGGML_WEBGPU=ON \
                                      -DEMDAWNWEBGPU_DIR=$(EMDAWNWEBGPU_DIR) \
                                      -DLLAMA_OPENSSL=OFF \
                                      -DGGML_OPENMP=OFF \
                                      -DLLAMA_BUILD_TESTS=OFF \
                                      -DLLAMA_BUILD_TOOLS=OFF \
                                      -DLLAMA_BUILD_EXAMPLES=OFF \
                                      -DLLAMA_BUILD_SERVER=OFF \
                                      -DLLAMA_BUILD_APP=OFF \
                                      -DGGML_WEBGPU_JSPI=ON \
                                      -DGGML_RPC=ON $(LLAMA_CMAKE_EXTRA) && \
        cmake --build $(BUILD_DIR) --config Release -j$(nproc)

$(LLAMA_CPP_LIBS): llama.cpp/build
