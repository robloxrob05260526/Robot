"""AI 放大貼圖：up(影像陣列 0..1, 倍率2或4) ；分塊、環狀邊界，結果依內容快取。
模型：Real-ESRGAN realesr-general-x4v3（BSD-3）的 ONNX 檔，放在 $SR_DIR/g.onnx"""
import hashlib, os, numpy as np, onnxruntime as ort
from PIL import Image
o=ort.SessionOptions(); o.intra_op_num_threads=int(os.environ.get('SR_T','4')); S=None; D=os.environ.get('SR_DIR','/home/user/sr'); C=D+'/cache'; os.makedirs(C,exist_ok=True)
def up(a,k=4,mix=.0):
    global S
    a8=(np.clip(a,0,1)*255+.5).astype(np.uint8); h=hashlib.md5(a8.tobytes()+str(a8.shape).encode()).hexdigest(); f=f'{C}/{h}.png'
    if os.path.exists(f): r=np.asarray(Image.open(f),np.float32)/255
    else:
        if S is None: S=ort.InferenceSession(D+'/g.onnx',o,providers=['CPUExecutionProvider'])
        H,W=a8.shape[:2]; P=12; T=256; x=np.pad(a8.astype(np.float32)/255,((P,P),(P,P),(0,0)),'wrap'); r=np.zeros((H*4,W*4,3),np.float32); n=S.get_inputs()[0].name
        for y in range(0,H,T):
            for z in range(0,W,T):
                h_,w_=min(T,H-y),min(T,W-z); q=S.run(None,{n:x[y:y+h_+2*P,z:z+w_+2*P].transpose(2,0,1)[None]})[0][0].transpose(1,2,0); r[y*4:(y+h_)*4,z*4:(z+w_)*4]=q[P*4:(P+h_)*4,P*4:(P+w_)*4]
        r=np.clip(r,0,1); Image.fromarray((r*255+.5).astype(np.uint8)).save(f+'.tmp.png',compress_level=1); os.replace(f+'.tmp.png',f)
    if k!=4: s=a.shape[0]*k; r=np.asarray(Image.fromarray((r*255+.5).astype(np.uint8)).resize((a.shape[1]*k,s),Image.LANCZOS),np.float32)/255
    return r
