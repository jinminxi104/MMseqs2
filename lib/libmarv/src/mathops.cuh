#ifndef MATH_OPS_CUH
#define MATH_OPS_CUH
#include <cuda_fp16.h>
#include <cooperative_groups.h>
#include <cooperative_groups/reduce.h>

// --- 将这段代码添加到 mathops.cuh 头部 (包含所有 include 之后) ---

#ifndef __CUDA_ARCH__
#define __CUDA_ARCH__ 0
#endif

// 1. 模拟 __vimax3_s16x2 (有符号16位3数最大值)
__device__ __forceinline__ unsigned int __vimax3_s16x2(unsigned int a, unsigned int b, unsigned int c) {
    short a0 = a & 0xFFFF; short a1 = a >> 16;
    short b0 = b & 0xFFFF; short b1 = b >> 16;
    short c0 = c & 0xFFFF; short c1 = c >> 16;
    short r0 = (a0 > b0) ? ((a0 > c0) ? a0 : c0) : ((b0 > c0) ? b0 : c0);
    short r1 = (a1 > b1) ? ((a1 > c1) ? a1 : c1) : ((b1 > c1) ? b1 : c1);
    return (unsigned int)(unsigned short)r0 | ((unsigned int)(unsigned short)r1 << 16);
}

// 2. 模拟 __viaddmax_s16x2 (先加后取最大)
__device__ __forceinline__ unsigned int __viaddmax_s16x2(unsigned int a, unsigned int b, unsigned int c) {
    short a0 = a & 0xFFFF; short a1 = a >> 16;
    short b0 = b & 0xFFFF; short b1 = b >> 16;
    short c0 = c & 0xFFFF; short c1 = c >> 16;
    // 注意：这里模拟 SIMD 加法，不处理溢出，通常 SIMD 指令是 wrap around
    short sum0 = a0 + b0;
    short sum1 = a1 + b1;
    short r0 = (sum0 > c0) ? sum0 : c0;
    short r1 = (sum1 > c1) ? sum1 : c1;
    return (unsigned int)(unsigned short)r0 | ((unsigned int)(unsigned short)r1 << 16);
}

// 3. [新增] 模拟 __viaddmax_s16x2_relu (先加后取最大，且结果非负)
// 逻辑：max(0, max(a+b, c))
__device__ __forceinline__ unsigned int __viaddmax_s16x2_relu(unsigned int a, unsigned int b, unsigned int c) {
    short a0 = a & 0xFFFF; short a1 = a >> 16;
    short b0 = b & 0xFFFF; short b1 = b >> 16;
    short c0 = c & 0xFFFF; short c1 = c >> 16;
    short sum0 = a0 + b0;
    short sum1 = a1 + b1;
    short tmp0 = (sum0 > c0) ? sum0 : c0;
    short tmp1 = (sum1 > c1) ? sum1 : c1;
    // ReLU: max(val, 0)
    short r0 = (tmp0 > 0) ? tmp0 : 0;
    short r1 = (tmp1 > 0) ? tmp1 : 0;
    return (unsigned int)(unsigned short)r0 | ((unsigned int)(unsigned short)r1 << 16);
}

// 4. [修正] 模拟 __vibmax_u16x2 (无符号最大值并记录位置)
// 修正：参数改为 bool* 指针，以匹配调用签名
__device__ __forceinline__ unsigned int __vibmax_u16x2(unsigned int a, unsigned int b, bool* max_a, bool* max_b) {
    unsigned short a0 = a & 0xFFFF; unsigned short a1 = a >> 16;
    unsigned short b0 = b & 0xFFFF; unsigned short b1 = b >> 16;
    unsigned short r0, r1;
    
    // 低16位
    if (a0 >= b0) { r0 = a0; *max_a = true; } 
    else          { r0 = b0; *max_a = false; }

    // 高16位
    if (a1 >= b1) { r1 = a1; *max_b = true; } 
    else          { r1 = b1; *max_b = false; }

    return (unsigned int)r0 | ((unsigned int)r1 << 16);
}

// 5. [新增] 模拟 __vibmax_s32 (有符号32位最大值并记录是否为a)
// 假设调用形式为 __vibmax_s32(a, b, &bool_var)
template <typename T>
__device__ __forceinline__ int __vibmax_s32(int a, int b, T* aIsMax) {
    if (a >= b) {
        *aIsMax = 1; // 兼容 bool 或 int
        return a;
    } else {
        *aIsMax = 0;
        return b;
    }
}
// 重载一个引用版本，以防调用的是引用
template <typename T>
__device__ __forceinline__ int __vibmax_s32(int a, int b, T& aIsMax) {
    if (a >= b) {
        aIsMax = 1; 
        return a;
    } else {
        aIsMax = 0;
        return b;
    }
}

// 6. [新增] 模拟 __vimax3_s32 (有符号32位3数最大值)
__device__ __forceinline__ int __vimax3_s32(int a, int b, int c) {
    int tmp = (a > b) ? a : b;
    return (tmp > c) ? tmp : c;
}

// ----------------------------------------
// 7. [新增] 模拟 __viaddmax_s32 (32位有符号整数：先加后取最大)
// 逻辑：max(a + b, c)
__device__ __forceinline__ int __viaddmax_s32(int a, int b, int c) {
    int sum = a + b;
    return (sum > c) ? sum : c;
}

// 8. [新增] 模拟 __viaddmax_s32_relu (32位有符号整数：先加后取最大，再 ReLU)
// 逻辑：max(0, max(a + b, c))
__device__ __forceinline__ int __viaddmax_s32_relu(int a, int b, int c) {
    int sum = a + b;
    int tmp = (sum > c) ? sum : c;
    return (tmp > 0) ? tmp : 0;
}

// from https://docs.nvidia.com/cuda/cuda-math-api/group__CUDA__MATH__INTRINSIC__HALF__CONSTANTS.html
#ifndef CUDART_ZERO_FP16
#define CUDART_ZERO_FP16 __ushort_as_half((unsigned short)0x0000U)
#endif

namespace cudasw4{

    template<class T>
    struct MathOps{};

    template<>
    struct MathOps<half2>{
        using Type = half;
        using VecType = half2;

        __host__ __device__
        static VecType zero_score(){
            return 	(make_half2(0,0));
        }

        __device__
        static VecType add(const VecType& a, const VecType& b){
            return __hadd2(a,b);
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return __hmax(a, b);
        }

        //max(a,b)
        __device__
        static VecType max(const VecType& a, const VecType& b){
            return __hmax2(a, b);
        }

        //max(a,b)
        __device__
        static VecType max(const VecType& a, const VecType& b, bool* a_xIsMax, bool* a_yIsMax){
            #if 0
                //uses prmt to extract x and y
                VecType result;
                if(a.x >= b.x){
                    result.x = a.x;
                    *a_xIsMax = true;
                }else{
                    result.x = b.x;
                    *a_xIsMax = false;
                }
                if(a.y >= b.y){
                    result.y = a.y;
                    *a_yIsMax = true;
                }else{
                    result.y = b.y;
                    *a_yIsMax = false;
                }
                return result;
            #else
                VecType result = max(a,b);
                if(a.x >= b.x){
                    *a_xIsMax = true;
                }else{
                    *a_xIsMax = false;
                }
                if(a.y >= b.y){
                    *a_yIsMax = true;
                }else{
                    *a_yIsMax = false;
                }
                return result;
            #endif
        }


        //max(a,b,c)
        __device__
        static VecType max3(const VecType& a, const VecType& b, const VecType& c){
            return __hmax2(a, __hmax2(b,c));
        }

        //max(a+b,c)
        __device__
        static VecType add_max(const VecType& a, const VecType& b, const VecType& c){
            return __hmax2(__hadd2(a,b), c);
        }

        //max(a+b,c)
        __device__
        static VecType add_max(const VecType& a, const VecType& b, const VecType& c, bool* sum_xIsMax, bool* sum_yIsMax){
            VecType sum = add(a,b);
            return max(sum, c, sum_xIsMax, sum_yIsMax);
        }

        //max(a+b,0)
        __device__
        static VecType add_relu(const VecType& a, const VecType& b){
            return add_max(a,b, make_half2(0,0));
        }

        //max(a+b,0)
        __device__
        static VecType add_relu(const VecType& a, const VecType& b, const VecType& zero){
            return add_max(a,b, zero);
        }

        //max(max(a + b, c), 0)
        __device__
        static VecType add_max_relu(const VecType& a, const VecType& b, const VecType& c){
            return max(add_max(a,b,c), make_half2(0,0));
        }

        template<class Group>
        __device__
        static VecType reduce_max(Group& group, VecType val){
            return cooperative_groups::reduce(group, val, [](const auto& l, const auto& r){return __hmax2(l,r);});
            //return cooperative_groups::reduce(group, val, cooperative_groups::greater<VecType>{});
        }
    };

    template<>
    struct MathOps<short2>{
        using Type = short;
        using VecType = short2;

        __host__ __device__
        static VecType zero_score(){
            return 	(make_short2(0,0));
        }

        __device__
        static unsigned int asUint(const short2& s){
            unsigned int u;
            memcpy(&u, &s, sizeof(unsigned int));
            return u;
        }

        __device__
        static VecType asVec(unsigned int u){
            VecType v;
            memcpy(&v, &u, sizeof(unsigned int));
            return v;
        }

        __device__
        static VecType add(const VecType& a, const VecType& b){
            return asVec(__vadd2(asUint(a), asUint(b)));
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return ::max(a, b);
        }

        //max(a,b)
        __device__
        static VecType max(const VecType& a, const VecType& b){
            return 	asVec(__vmaxs2(asUint(a), asUint(b)));
        }

        //max(a,b)
        __device__
        static VecType max(const VecType& a, const VecType& b, bool* a_xIsMax, bool* a_yIsMax){
            return  asVec(__vibmax_u16x2(asUint(a), asUint(b), a_xIsMax, a_yIsMax));
        }

        //max(a,b,c)
        __device__
        static VecType max3(const VecType& a, const VecType& b, const VecType& c){
            return 	asVec(__vimax3_s16x2(asUint(a), asUint(b), asUint(c)));
        }

        //max(a+b,c)
        __device__
        static VecType add_max(const VecType& a, const VecType& b, const VecType& c){
            return 	asVec(__viaddmax_s16x2(asUint(a), asUint(b), asUint(c)));
        }

        //max(a+b,c)
        __device__
        static VecType add_max(const VecType& a, const VecType& b, const VecType& c, bool* sum_xIsMax, bool* sum_yIsMax){
            VecType sum = add(a,b);
            return max(sum, c, sum_xIsMax, sum_yIsMax);
        }

        //max(a+b,0)
        __device__
        static VecType add_relu(const VecType& a, const VecType& b){
            return add_max(a,b, make_short2(0,0));
        }

        //max(a+b,0)
        __device__
        static VecType add_relu(const VecType& a, const VecType& b, const VecType& zero){
            return asVec(__viaddmax_s16x2(asUint(a), asUint(b), asUint(zero)));
        }

        //max(max(a + b, c), 0)
        __device__
        static VecType add_max_relu(const VecType& a, const VecType& b, const VecType& c){
            return asVec(__viaddmax_s16x2_relu(asUint(a), asUint(b), asUint(c)));
        }

        template<class Group>
        __device__
        static VecType reduce_max(Group& group, VecType val){
            return asVec(cooperative_groups::reduce(group, asUint(val), [](const auto& l, const auto& r){return __vmaxs2(l,r);}));
            //return cooperative_groups::reduce(group, val, cooperative_groups::greater<VecType>{});
        }
    };


    template<>
    struct MathOps<float>{
        using Type = float;

        __device__
        static Type add(const Type& a, const Type& b){
            return a + b;
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return ::max(a,b);
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b, bool* firstIsMax){
            if(a >= b){
                *firstIsMax = true;
                return a;
            }else{
                *firstIsMax = false;
                return b;
            }
        }

        //max(a,b,c)
        __device__
        static Type max3(const Type& a, const Type& b, const Type& c){
            return max(a,max(b,c));
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c){
            return max(a+b,c);
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c, bool* firstIsMax){
            if(a+b >= c){
                *firstIsMax = true;
                return a+b;
            }else{
                *firstIsMax = false;
                return c;
            }
        }

        //max(a+b,0)
        __device__
        static Type add_relu(const Type& a, const Type& b){
            return add_max(a,b,0.0f);
        }

        //max(max(a + b, c), 0)
        __device__
        static Type add_max_relu(const Type& a, const Type& b, const Type& c){
            return max(add_max(a,b,c), 0.0f);
        }

        template<class Group>
        __device__
        static Type reduce_max(Group& group, Type val){
            return cooperative_groups::reduce(group, val, cooperative_groups::greater<Type>{});
        }
    };


    template<>
    struct MathOps<int>{
        using Type = int;

        __device__
        static Type add(const Type& a, const Type& b){
            return a + b;
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return ::max(a,b);
        }

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b, bool* firstIsMax){
            return __vibmax_s32(a, b, firstIsMax);
        } 

        //max(a,b,c)
        __device__
        static Type max3(const Type& a, const Type& b, const Type& c){
            return __vimax3_s32(a,b,c);
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c){
            return __viaddmax_s32(a,b,c);
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c, bool* firstIsMax){
            return __vibmax_s32(a+b, c, firstIsMax);
        }

        //max(a+b,0)
        __device__
        static Type add_relu(const Type& a, const Type& b){
            return add_max(a,b, 0);
        }

        //max(max(a + b, c), 0)
        __device__
        static Type add_max_relu(const Type& a, const Type& b, const Type& c){
            return __viaddmax_s32_relu(a,b,c);
        }    

        template<class Group>
        __device__
        static Type reduce_max(Group& group, Type val){
            return cooperative_groups::reduce(group, val, cooperative_groups::greater<Type>{});
        }
    };

    template<>
    struct MathOps<half>{
        using Type = half;

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return __hmax(a,b);
        }

        //max(a,b,c)
        __device__
        static Type max3(const Type& a, const Type& b, const Type& c){
            return max(a,max(b,c));
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c){
            return max(a+b,c);
        }

        //max(a+b,0)
        __device__
        static Type add_relu(const Type& a, const Type& b){
            return add_max(a,b, CUDART_ZERO_FP16);
        }

        //max(max(a + b, c), 0)
        __device__
        static Type add_max_relu(const Type& a, const Type& b, const Type& c){
            return max(add_max(a,b,c), CUDART_ZERO_FP16);
        }

        template<class Group>
        __device__
        static Type reduce_max(Group& group, Type val){
            return cooperative_groups::reduce(group, val, cooperative_groups::greater<Type>{});
        }
    };

    template<>
    struct MathOps<short>{
        using Type = short;

        //max(a,b)
        __device__
        static Type max(const Type& a, const Type& b){
            return ::max(a,b);
        }

        //max(a,b,c)
        __device__
        static Type max3(const Type& a, const Type& b, const Type& c){
            return max(a,max(b,c));
        }

        //max(a+b,c)
        __device__
        static Type add_max(const Type& a, const Type& b, const Type& c){
            return max(a+b,c);
        }

        //max(a+b,0)
        __device__
        static Type add_relu(const Type& a, const Type& b){
            return add_max(a,b,0);
        }

        //max(max(a + b, c), 0)
        __device__
        static Type add_max_relu(const Type& a, const Type& b, const Type& c){
            return max(add_max(a,b,c), 0);
        }

        template<class Group>
        __device__
        static Type reduce_max(Group& group, Type val){
            return cooperative_groups::reduce(group, val, cooperative_groups::greater<Type>{});
        }
    };


} //namespace cudasw4

#endif
