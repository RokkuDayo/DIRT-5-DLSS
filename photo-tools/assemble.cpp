#include <windows.h>
#include <dxcapi.h>
#include <wrl/client.h>
#include <cstdio>
using Microsoft::WRL::ComPtr;
#define OK(x) if(auto hr=(x);FAILED(hr)){printf("%d %x\n",__LINE__,hr);return 1;}
int main(){
ComPtr<IDxcUtils> u;OK(DxcCreateInstance(CLSID_DxcUtils,IID_PPV_ARGS(&u)));
ComPtr<IDxcAssembler> a;OK(DxcCreateInstance(CLSID_DxcAssembler,IID_PPV_ARGS(&a)));
ComPtr<IDxcBlobEncoding> b;OK(u->LoadFile(L"preview.ll",nullptr,&b));
ComPtr<IDxcOperationResult> r;OK(a->AssembleToContainer(b.Get(),&r));
ComPtr<IDxcBlob> out;
for(int i=0;i<2;i++){
HRESULT h;OK(r->GetStatus(&h));if(FAILED(h)){ComPtr<IDxcBlobEncoding> e;r->GetErrorBuffer(&e);printf("%s",(char*)e->GetBufferPointer());return 2;}
OK(r->GetResult(&out));if(i)break;
ComPtr<IDxcValidator> v;OK(DxcCreateInstance(CLSID_DxcValidator,IID_PPV_ARGS(&v)));OK(v->Validate(out.Get(),0,&r));}
FILE* f;fopen_s(&f,"preview.bin","wb");fwrite(out->GetBufferPointer(),1,out->GetBufferSize(),f);fclose(f);printf("validated %zu\n",out->GetBufferSize());}
