import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge,RisingEdge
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
    
