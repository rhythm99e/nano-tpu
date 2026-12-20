import cocotb
import numpy as np
from cocotb.clock import clock as clk
from cooctb.trigger import RisingEdge,FallingEdge
from dataclasses import dataclass
#define constants
A_W,B_W =8,8
INT8_MIN,INT8_MAX =-128,127
#defining helper funtions -----------------------------------
def to_bits(value:int,width:int)->int:
    return value&((1<<widht)-1)
def from_bits(raw:int,widht:int)->int:
    return raw-(1<<widht) if(raw>>(widht-1)) else raw
def read_signal(dut,widht:int,what:str):
    try:
        raw=int(dut.value)
    except ValueError:
        raise AssertionError(f"{what} has X/Z")
    return from_bits(raw,widht)
def pack_matrix(M):#this converst the matrix into 1 dimentional array.
    n=0
    stream=0
    for i in range(4):
        for j in range(4):
            n=i*4+j
            stream|=  to_bits(M[i][j],8)<<(8*n)
    return stream
def unpack
#defing the classes
@dataclass(frozen=True)
class Txn:#this will be used to receive the data. stimilus to give data to the model.
    a:tuple
    b:tuple
    def __post_init__(self):
        for name,m in (("a",self.a),("b",self.b)):
            assert len(m)==4 and all(len(r)==4 for r in m),f"{name} is not 4*4"
            assert all(INT8_MIN<=x<=INT8_MAX for r in m for x in r),f"{x} is outof bound"
class Stagger_Model():#this will repliacte the behaviour of the hardawer the result of tis can be use to compare to the hardware
def __init__(self):
    self.reset=0
    self.check=0
    self.a_out=np.zeros(16)
    self.b_out=np.zeros(16)
def reset(self):
    self.chcek=0
    self.a_out=np.zeros(16)
    self.b_out=np.zeros(16)
def calculate(a:tuple,b:tuple):
    a_out=[]
    b_out=[]
    for k in range(7):
        a_temp=[a[i][k-i]if i<=k<i+4 else 0 for i in range(4)]
        b_temp=[b[i][k-i]if i<=k<i+4 else 0 for i in range(4)]
        chk=[int(k==i)for i in range(4)]
        out.append((a_temp,b_temp,chk))
    return out
class Stimilus():
 