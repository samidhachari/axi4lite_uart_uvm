`timescale 1ns/1ps

package uart_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    class uart_txn extends uvm_sequence_item;
        rand bit        write;
        rand bit [3:0]  addr;
        rand bit [31:0] data;
        bit      [31:0] observed_rdata;

        constraint c_addr { addr inside {4'h0, 4'h4, 4'h8}; }
        constraint c_ascii {
            if (write && addr == 4'h0)
                data inside {[8'h41:8'h5A], [8'h61:8'h7A]};
        }

        `uvm_object_utils_begin(uart_txn)
            `uvm_field_int(write,          UVM_ALL_ON)
            `uvm_field_int(addr,           UVM_ALL_ON)
            `uvm_field_int(data,           UVM_ALL_ON)
            `uvm_field_int(observed_rdata, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "uart_txn");
            super.new(name);
        endfunction
    endclass

    class uart_seq extends uvm_sequence #(uart_txn);
        `uvm_object_utils(uart_seq)

        function new(string name = "uart_seq");
            super.new(name);
        endfunction

        task body();
            uart_txn tr;
            for (int i = 0; i < 8; i++) begin
                tr = uart_txn::type_id::create($sformatf("tr_%0d", i));
                start_item(tr);
                assert(tr.randomize() with { write == 1'b1; addr == 4'h0; });
                finish_item(tr);

                do begin
                    tr = uart_txn::type_id::create("poll_status");
                    start_item(tr);
                    assert(tr.randomize() with { write == 1'b0; addr == 4'h8; });
                    finish_item(tr);
                end while (tr.observed_rdata[1] == 1'b1);
            end
        endtask
    endclass

    typedef uvm_sequencer #(uart_txn) uart_sequencer;

    class uart_driver extends uvm_driver #(uart_txn);
        `uvm_component_utils(uart_driver)
        virtual axi_if vif;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual axi_if)::get(this, "", "vif", vif))
                `uvm_fatal("NO_VIF", "Virtual axi_if not set for uart_driver")
        endfunction

        task run_phase(uvm_phase phase);
            uart_txn tr;
            vif.cb.AWVALID <= 1'b0;
            vif.cb.WVALID  <= 1'b0;
            vif.cb.BREADY  <= 1'b0;
            vif.cb.ARVALID <= 1'b0;
            vif.cb.RREADY  <= 1'b0;
            vif.cb.uart_rx <= 1'b1;

            wait (vif.ARESETN === 1'b1);
            @(vif.cb);

            forever begin
                seq_item_port.get_next_item(tr);
                if (tr.write) begin
                    vif.cb.AWADDR  <= tr.addr;
                    vif.cb.AWVALID <= 1'b1;
                    vif.cb.WDATA   <= tr.data;
                    vif.cb.WSTRB   <= 4'hF;
                    vif.cb.WVALID  <= 1'b1;
                    do @(vif.cb); while (!(vif.cb.AWREADY && vif.cb.WREADY));
                    vif.cb.AWVALID <= 1'b0;
                    vif.cb.WVALID  <= 1'b0;

                    vif.cb.BREADY <= 1'b1;
                    do @(vif.cb); while (!vif.cb.BVALID);
                    vif.cb.BREADY <= 1'b0;
                end else begin
                    vif.cb.ARADDR  <= tr.addr;
                    vif.cb.ARVALID <= 1'b1;
                    do @(vif.cb); while (!vif.cb.ARREADY);
                    vif.cb.ARVALID <= 1'b0;

                    vif.cb.RREADY <= 1'b1;
                    do @(vif.cb); while (!vif.cb.RVALID);
                    tr.observed_rdata = vif.cb.RDATA;
                    vif.cb.RREADY <= 1'b0;
                end
                seq_item_port.item_done();
            end
        endtask
    endclass

    class uart_monitor extends uvm_monitor;
        `uvm_component_utils(uart_monitor)
        virtual axi_if vif;
        uvm_analysis_port #(uart_txn) ap;

        function new(string name, uvm_component parent);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual axi_if)::get(this, "", "vif", vif))
                `uvm_fatal("NO_VIF", "Virtual axi_if not set for uart_monitor")
        endfunction

        task run_phase(uvm_phase phase);
            uart_txn tr;
            wait (vif.ARESETN === 1'b1);
            forever begin
                @(vif.cb);
                if (vif.cb.AWVALID && vif.cb.AWREADY && vif.cb.WVALID && vif.cb.WREADY) begin
                    tr = uart_txn::type_id::create("mon_wr");
                    tr.write = 1'b1;
                    tr.addr  = vif.cb.AWADDR;
                    tr.data  = vif.cb.WDATA;
                    ap.write(tr);
                end
            end
        endtask
    endclass

    class uart_coverage extends uvm_subscriber #(uart_txn);
        `uvm_component_utils(uart_coverage)

        bit [3:0] cov_addr;
        bit [7:0] cov_data;
        bit       cov_write;

        covergroup uart_cov;
            option.per_instance = 1;
            addr_cp: coverpoint cov_addr { bins regs[] = {4'h0, 4'h4, 4'h8}; }
            data_cp: coverpoint cov_data { bins upper[] = {[8'h41:8'h5A]}; bins lower[] = {[8'h61:8'h7A]}; }
            rw_cp:   coverpoint cov_write { bins write = {1}; bins read = {0}; }
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            uart_cov = new();
        endfunction

        function void write(uart_txn t);
            cov_addr  = t.addr;
            cov_data  = t.data[7:0];
            cov_write = t.write;
            uart_cov.sample();
        endfunction
    endclass

    class uart_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(uart_scoreboard)
        uvm_analysis_imp #(uart_txn, uart_scoreboard) imp;

        virtual axi_if vif;
        byte expected_q[$];
        int  clks_per_bit = 4;
        int  pass_cnt, fail_cnt;

        function new(string name, uvm_component parent);
            super.new(name, parent);
            imp = new("imp", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            void'(uvm_config_db#(virtual axi_if)::get(this, "", "vif", vif));
            void'(uvm_config_db#(int)::get(this, "", "clks_per_bit", clks_per_bit));
        endfunction

        function void write(uart_txn t);
            if (t.write && t.addr == 4'h0)
                expected_q.push_back(t.data[7:0]);
        endfunction

        task run_phase(uvm_phase phase);
            byte rx_byte, exp_byte;
            int  half_bit = clks_per_bit / 2;
            wait (vif.ARESETN === 1'b1);
            forever begin
                @(posedge vif.ACLK);
                if (vif.uart_tx === 1'b0) begin
                    repeat (clks_per_bit + half_bit) @(posedge vif.ACLK);
                    for (int i = 0; i < 8; i++) begin
                        rx_byte[i] = vif.uart_tx;
                        repeat (clks_per_bit) @(posedge vif.ACLK);
                    end
                    if (vif.uart_tx !== 1'b1) begin
                        `uvm_error("SCB_STOP", "UART TX stop bit framing error")
                        fail_cnt++;
                    end
                    if (expected_q.size() == 0) begin
                        `uvm_error("SCB", $sformatf("Unexpected UART TX byte 0x%02h", rx_byte))
                        fail_cnt++;
                    end else begin
                        exp_byte = expected_q.pop_front();
                        if (rx_byte === exp_byte) begin
                            `uvm_info("SCB", $sformatf("MATCH: 0x%02h ('%s')", rx_byte, rx_byte), UVM_LOW)
                            pass_cnt++;
                        end else begin
                            `uvm_error("SCB", $sformatf("MISMATCH: exp=0x%02h got=0x%02h", exp_byte, rx_byte))
                            fail_cnt++;
                        end
                    end
                end
            end
        endtask

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SCB_SUMMARY", $sformatf("PASS=%0d FAIL=%0d PENDING=%0d",
                      pass_cnt, fail_cnt, expected_q.size()), UVM_NONE)
            if (fail_cnt > 0 || expected_q.size() > 0)
                `uvm_error("SCB_FAIL", "UART scoreboard detected mismatches or leftover bytes")
        endfunction
    endclass

    class uart_env extends uvm_env;
        `uvm_component_utils(uart_env)
        uart_sequencer  sqr;
        uart_driver     drv;
        uart_monitor    mon;
        uart_coverage   cov;
        uart_scoreboard scb;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            sqr = uart_sequencer::type_id::create("sqr", this);
            drv = uart_driver::type_id::create("drv", this);
            mon = uart_monitor::type_id::create("mon", this);
            cov = uart_coverage::type_id::create("cov", this);
            scb = uart_scoreboard::type_id::create("scb", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            drv.seq_item_port.connect(sqr.seq_item_export);
            mon.ap.connect(cov.analysis_export);
            mon.ap.connect(scb.imp);
        endfunction
    endclass

    class uart_test extends uvm_test;
        `uvm_component_utils(uart_test)
        uart_env env;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = uart_env::type_id::create("env", this);
        endfunction

        task run_phase(uvm_phase phase);
            uart_seq seq = uart_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.start(env.sqr);
            #500;
            phase.drop_objection(this);
        endtask
    endclass
endpackage