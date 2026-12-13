import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge,RisingEdge
from dataclasses import dataclass
import os
import random
#defining constants
A_W,B_W,ACC_W =8,8,32
INT8_MIN,INT8_MAX =-128,127
CORNERS = [INT8_MIN, INT8_MIN + 1, -2, -1, 0, 1, 2, INT8_MAX - 1, INT8_MAX]#this is to define the corner cases. they are the cases which i think could cause problem. cause if the clk is mismatche then one can miss 
SEED = int(os.environ.get("SEED", random.randrange(2**32)))#to inject random values
#definign helper funtion:
def to_bits(value:int,width:int)->int:#this function will help the convert the python signed to hardware unsigned. 
    return value & ((1<<width)-1)
def from_bits(raw:int,width:int)->int:#this takes from the model and gives to python. this is mainly to handel the -ve
    return raw-(1<<width) if raw>>(width-1) else raw
def read_signed(handel,width:int,what:str)->int:
    try:
     raw =int(handel.value)#takes that form hardware.
    except ValueError:
        raise AssertionError(f"{what} has a X/Z bits")
    return from_bits(raw,width)
#----------------------------------------------------------------------------
#defining classes
@dataclass(frozen=True)
class Txn:#this will be used to receive data
  a:int
  b:int
  check:int
  def __post_init__(self):
    assert INT8_MIN<=self.a<=INT8_MAX, f" a out of range"
    assert INT8_MIN<=self.b<=INT8_MAX, f"b out of range "
    assert self.check in(0,1), f"not a valid value for check"
class PEModel:
    def __init__(self):
        self.acc=0
    def reset(self):
        self.acc=0
    def accumulate(self,t:Txn)->int:
        prod=t.a*t.b
        self.acc=(prod if t.check else prod+self.acc)
        return self.acc
class Stimulus:
    #this class is responsible for creating the inputs which will be tested against the hardware
    def __init__(self,rng):
        self.rng=rng
    def operand(self,corner_prob:float=0.3):
        if self.rng.random()<corner_prob:
            return self.rng.choice(CORNERS),self.rng.choice(CORNERS)#for a and b
        return self.rng.randint(INT8_MIN,INT8_MAX),self.rng.randint(INT8_MIN,INT8_MAX)
    def random(self,n:int=10,check_prob:float=0.3,corner_prob:float=0.2):#we use this only . and tweek the prob if we want near to edge or just random
        return[
            Txn(*self.operand(corner_prob),int(self.rng.random()<check_prob))#it returs a Txn object which can be used to stimulate late on.
            for _ in range(n)
        ]
class Bench:
    def __init__(self,dut,seed):
        self.dut=dut
        self.seed=seed
        self.rng=random.Random(seed)
        self.model=PEModel()#this is the data against which i will check
        self.stimulus=Stimulus(self.rng)
    async def start(self):
        d=self.dut
        cocotb.start_soon(Clock(d.clk,10,"ns").start())
        await self.reset()
    async def reset(self,cycle:int=2):
        d=self.dut
        await FallingEdge(d.clk)
        d.reset.value=1
        d.a_in.value=0
        d.b_in.value=0
        d.check.value=0
        for _ in range(cycle):#we can decide how many clk edges to wait 
           await RisingEdge(d.clk)
        await FallingEdge(d.clk)
        d.reset.value=0
        self.model.reset()#this will call the function of PEModel to replicate the behaviout of the hardware
        got =read_signed(d.result,ACC_W,"result")
        assert got==0 ,f"failed the reset test expected 0, got {got}"
    async def cycle(self,tx:Txn):
        d=self.dut
        d.a_in.value=tx.a
        d.b_in.value=tx.b
        d.check.value=tx.check
        await RisingEdge(d.clk)
        await FallingEdge(d.clk)#this helps us deal with metastabiltiy. cause after this the signals are captured and are stable
        expected=self.model.accumulate(tx)
        got=read_signed(d.result,ACC_W,"result")
        assert got==expected,f"the results dont match got {got} expected was {expected}"

    async def run(self,txn:Txn):
        for t in txn:
            await self.cycle(t)
    async def run_random(self,cycles:int=2,check_prob:float=0.3,corner_prob:float=0.2):
        await self.run(self.stimulus.random(cycles,check_prob,corner_prob))
    ##-------------------------------------------------------------------------------------------


@cocotb.test()
async def test_load(dut):
    cocotb.start_soon(Clock(dut.clk,10,"ns").start())#the starta soon helps us run clock in parallel while the clock is there to help us crete clk and assign to dut.clk
    #at initial we set all the vaues as 0
    dut.reset.value=1
    dut.a_in.value=0
    dut.b_in.value=0
    dut.check.value=0
    #we wait for one clk cycle. cause if we dont and set the reset then at the same time reset will have two value which wont work. 
    #the basic rule is you have to use await to make the module wait. without it there wont be concept of time right. so one wire will be assigned multiple time even
    #when you are trying to assign value at different point in time.
    await RisingEdge(dut.clk)#taking the dut clk as ref it waits for rising edge.
    await FallingEdge(dut.clk)
    await RisingEdge(dut.clk)#cause one full cycle is rising falling and rising.
    dut.reset.value=0
    dut.check.value=1#in the pe module this will make sure that prev data if any wont corrupt the new calculation
    dut.a_in.value=3
    dut.b_in.value=4
    await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)#i dont have to wati for the full cycle . falling edge makes sure data is tehre
    result=int(dut.result.value)
    assert result ==12 
@cocotb.test()
async def test_basic(dut):
    bench=Bench(dut,SEED)
    await bench.start()
    await bench.cycle(Txn(3,4,0))
@cocotb.test()
async def test_random(dut):
    bench=Bench(dut,SEED)
    await bench.start()
    await bench.run_random(7,0.4,0.1)
@cocotb.test()
async def test_corner(dut):
    bench=Bench(dut,SEED)
    await bench.start()
    await bench.run_random(7,0.2,0.6)

    
