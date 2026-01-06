export CUDA_PATH=/opt/maca
export CUDA_ROOT=/opt/maca
export PATH=$PATH:/opt/maca/bin
export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/opt/maca/lib:/opt/maca/lib64
export CMAKE_CUDA_COMPILER_TOOLKIT_ROOT=/opt/maca

cmake -DCMAKE_BUILD_TYPE=RELEASE -DCMAKE_INSTALL_PREFIX=. -DENABLE_CUDA=1   -DCMAKE_CUDA_COMPILER=mxcc -DCMAKE_CUDA_ARCHITECTURES=OFF -DCMAKE_CUDA_IMPLICIT_LINK_DIRECTORIES="/opt/maca/lib;/opt/maca/lib64"   -DCUDA_TOOLKIT_ROOT_DIR="/opt/maca"   -DCMAKE_CUDA_COMPILER_WORKS=1 -DCMAKE_CUDA_COMPILER_TOOLKIT_ROOT="/opt/maca"  -DCMAKE_CUDA_ABI_COMPILED=ON -DCUDAToolkit_INCLUDE_DIR="/opt/maca/include/;/opt/maca/tools/cu-bridge/include/" -DCUDAToolkit_ROOT="/opt/maca" -D_CMAKE_CUDA_WHOLE_FLAG="" -D_CMAKE_CUDA_RDC_FLAG="" -DCMAKE_CUDA_COMPILER_WORKS=1  -DCMAKE_CUDA_COMPILE_OBJECT='<CMAKE_CUDA_COMPILER> <DEFINES> <INCLUDES> <FLAGS> -c <SOURCE> -o <OBJECT>' -DCMAKE_CUDA_FLAGS=" -I/opt/maca/tools/cu-bridge/include  -I/opt/maca/include/mcr  -I/opt/maca/include -std=c++17 "  -DCMAKE_CXX_FLAGS="-I/opt/maca/tools/cu-bridge/include  -I/opt/maca/include/mcr -I/opt/maca/include -std=c++17 " -DCMAKE_CXX_STANDARD=17  -DCMAKE_EXE_LINKER_FLAGS="-L/opt/maca/lib -lmccompiler -lmcruntime -lcudart -lruntime_cu -lsymbol_cu  -no-pie "  ..
#-DCMAKE_CUDA_FLAGS="-D__NVCC__"
