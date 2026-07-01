`timescale 1ns/1ps

module automaticDoor_tb;

	logic clk;
	logic rst_n;

	logic echo;
	logic trig;
	logic doorOpen;

	// ------------------------------------------------------------
	// DUT: automaticDoor contains distanceSensor internally
	// ------------------------------------------------------------
	automaticDoor automaticDoor_dut (
		.clk     (clk),
		.rst_n   (rst_n),
		.echo    (echo),
		.trig    (trig),
		.doorOpen(doorOpen)
	);

	// ------------------------------------------------------------
	// Clock generation: 10 ns period
	// ------------------------------------------------------------
	initial begin
		clk = 1'b0;
		forever #5 clk = ~clk;
	end

	// ------------------------------------------------------------
	// Reset task
	// ------------------------------------------------------------
	task reset_dut;
		begin
			rst_n = 1'b0;
			echo  = 1'b0;

			repeat (5) @(posedge clk);

			rst_n = 1'b1;

			repeat (5) @(posedge clk);
		end
	endtask

	// ------------------------------------------------------------
	// Fake ultrasonic echo pulse
	//
	// echo_cycles < CLOSE_THRESHOLD  -> close object
	// echo_cycles >= CLOSE_THRESHOLD -> far object
	// ------------------------------------------------------------
	task send_echo_pulse(input int echo_cycles);
		begin
			// Wait until sensor sends trigger pulse
			wait(trig == 1'b1);

			// Wait until trigger pulse ends
			wait(trig == 1'b0);

			// Small delay before echo starts
			repeat (3) @(posedge clk);

			echo = 1'b1;
			repeat (echo_cycles) @(posedge clk);
			echo = 1'b0;

			// Give sensor time to enter COMPARE/DONE
			repeat (5) @(posedge clk);

			$display("time=%0t echo_cycles=%0d distanceClose=%b doorOpen=%b door_state=%0d sensor_state=%0d hold_count=%0d",
			         $time,
			         echo_cycles,
			         automaticDoor_dut.distanceClose,
			         doorOpen,
			         automaticDoor_dut.current_state,
			         automaticDoor_dut.dist_sensor_inst.current_state,
			         automaticDoor_dut.hold_count);
		end
	endtask

	task print_status(input string label);
		begin
			$display("%s time=%0t distanceClose=%b doorOpen=%b door_state=%0d sensor_state=%0d hold_count=%0d",
			         label,
			         $time,
			         automaticDoor_dut.distanceClose,
			         doorOpen,
			         automaticDoor_dut.current_state,
			         automaticDoor_dut.dist_sensor_inst.current_state,
			         automaticDoor_dut.hold_count);
		end
	endtask

	initial begin
		$dumpfile("automaticDoor_tb.vcd");
		$dumpvars(0, automaticDoor_tb);

		$display("Starting quick simulation testbench...");

		reset_dut();

		// ------------------------------------------------------------
		// Test 1: Close object
		// echo = 50 cycles, threshold = 100
		// distanceClose should become 1 and door should open
		// ------------------------------------------------------------
		$display("\nTEST 1: Close object, door should open");

		send_echo_pulse(50);

		repeat (3) @(posedge clk);

		if(automaticDoor_dut.distanceClose == 1'b1)
			$display("PASS: distanceClose went high for close object");
		else
			$display("ERROR: distanceClose did not go high for close object");

		if(doorOpen == 1'b1)
			$display("PASS: door opened for close object");
		else
			$display("ERROR: door did not open for close object");

		print_status("After close object:");


		// ------------------------------------------------------------
		// Test 2: Close object again while open
		// This should reset hold_count and keep door open
		// ------------------------------------------------------------
		$display("\nTEST 2: Close object again while open, hold_count should reset");

		repeat (5) @(posedge clk);
		print_status("Before second close measurement:");

		send_echo_pulse(50);

		repeat (3) @(posedge clk);

		if(doorOpen == 1'b1)
			$display("PASS: door stayed open after repeated close detection");
		else
			$display("ERROR: door closed even though object was detected again");

		print_status("After second close object:");


		// ------------------------------------------------------------
		// Test 3: Far object
		// echo = 150 cycles, threshold = 100
		// distanceClose should become 0
		// door should hold open for HOLD_TIME, then close
		// ------------------------------------------------------------
		$display("\nTEST 3: Far object, door should hold open then close");

		send_echo_pulse(150);

		repeat (3) @(posedge clk);

		if(automaticDoor_dut.distanceClose == 1'b0)
			$display("PASS: distanceClose went low for far object");
		else
			$display("ERROR: distanceClose stayed high for far object");

		if(doorOpen == 1'b1)
			$display("PASS: door still open immediately after object leaves");
		else
			$display("ERROR: door closed too early");

		print_status("Immediately after far object:");

		// HOLD_TIME is 10 in your automaticDoor, so wait more than that
		repeat (15) @(posedge clk);

		if(doorOpen == 1'b0)
			$display("PASS: door closed after HOLD_TIME expired");
		else
			$display("ERROR: door did not close after HOLD_TIME expired");

		print_status("After hold time expired:");


		// ------------------------------------------------------------
		// Test 4: Close object appears again after door closed
		// Door should open again
		// ------------------------------------------------------------
		$display("\nTEST 4: Close object appears again after door closed");

		send_echo_pulse(50);

		repeat (3) @(posedge clk);

		if(automaticDoor_dut.distanceClose == 1'b1 && doorOpen == 1'b1)
			$display("PASS: door reopened when close object appeared again");
		else
			$display("ERROR: door did not reopen correctly");

		print_status("After reopen test:");


		repeat (20) @(posedge clk);

		$display("\nQuick simulation finished.");
		$finish;
	end

endmodule