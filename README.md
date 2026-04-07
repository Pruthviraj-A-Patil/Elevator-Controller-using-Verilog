# 🛗 Elevator Controller using Verilog

## 📌 Introduction

This project implements a basic **Elevator Control System** using Verilog. It simulates the behavior of an elevator that moves between floors based on user requests and control logic.

The design demonstrates how digital systems can be modeled using **hardware description languages (HDL)**.

---

## 🎯 Objectives

* Design an elevator control system using Verilog
* Simulate floor movement and request handling
* Understand sequential and combinational logic

---

## 🎯 Features

* Handles multiple floor requests
* Simulates upward and downward movement
* Maintains current floor status
* Uses control logic to decide direction
* Includes testbench for simulation

---

## 🧠 Concepts Used

* Finite State Machine (FSM)
* Sequential logic
* Combinational logic
* Verilog HDL design
* Simulation using testbench

---

## 🛠️ Technologies Used

* Language: Verilog HDL
* Simulation Tool: ModelSim / Vivado / any Verilog simulator

---

## ▶️ How to Run

### Step 1: Compile

```bash
iverilog elevator_controller.v elevator_tb.v -o elevator
```

### Step 2: Run

```bash
vvp elevator
```

---

## 📋 Working

1. Elevator starts at an initial floor
2. User requests a floor
3. Controller decides direction (up/down)
4. Elevator moves step-by-step
5. Stops when the requested floor is reached

---

## ⚠️ Limitations

* Basic simulation (no real hardware)
* Limited number of floors
* No advanced scheduling algorithm

---

## 🔮 Future Scope

* Add priority-based scheduling
* Implement multiple elevators
* Connect with real hardware (FPGA)
* Add display system for floor indication

---

## 👨‍💻 Developer

Pruthviraj Patil

---

## ⭐ Conclusion

This project demonstrates how a real-world system like an elevator can be designed and simulated using Verilog, helping in understanding digital system design concepts.
