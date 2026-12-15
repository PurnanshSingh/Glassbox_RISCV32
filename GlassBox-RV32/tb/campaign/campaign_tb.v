`timescale 1ns / 1ps

module campaign_tb;
    localparam E = `EPOCH;
    localparam W = `WIDTH;
    localparam N = 7936;
    localparam NOP = 32'h00000013;
    reg clk, rst, prog;
    reg [31:0] addr, word;
    wire prog_error, fault, halted;
    wire [3:0] code;
    wire [31:0] pc, ins;
    wire diag, recorded, err1, meta1, valid;
    wire [31:0] when_seen, saved_pc, saved_ins;
    wire [4:0] which;
    wire [W-1:0] win;
    wire [2:0] hist, report_status;
    wire alarm = fault || halted || diag || recorded;
    wire [31:0] width = win;
    reg [47:0] vectors [0:N-1];
    reg [31:0] image [0:67];
    reg [4:0] src, dst, pos;
    integer wc, vc, ic, dc, id, fd, k, c, errors, start_errors;
    integer detected, localized, contained, controls, observations;
    reg control_ok, false_positive, early, guarded, sdc, hit, available, covers;
    integer actual, latency, measured, lower, upper;
    wire [142:0] evidence = {recorded,when_seen,saved_pc,saved_ins,which,err1,meta1,hist,width,report_status,valid};

    `DUT
`ifndef BASELINE
    #(.EPOCH_BITS(E))
`endif
    dut(
        .clk(clk), .rst(rst), .prog_mode(prog), .prog_we(prog),
        .prog_addr(addr), .prog_data(word), .prog_error(prog_error),
        .pc(pc), .instruction(ins), .fault(fault), .cpu_halt(halted), .fault_code(code),
        .alu_result(), .writeback_data(), .diagnostic_code(), .ecall(), .ebreak()
`ifndef BASELINE
        ,.diagnostic_fault(diag), .record_valid(recorded), .fault_cycle(when_seen),
        .fault_pc(saved_pc), .fault_instruction(saved_ins), .fault_rs1(which),
        .fault_rs1_error(err1), .fault_rs1_metadata_error(meta1),
        .fault_rs1_history(hist), .fault_rs1_window(win),
        .fault_rs1_status(report_status), .fault_rs1_window_valid(valid),
        .fault_phase(), .fault_rs2(), .fault_rs2_error(), .fault_rs2_metadata_error(),
        .fault_rs2_window(), .fault_rs2_history(), .fault_rs2_status(), .fault_rs2_window_valid()
`endif
    );
`ifdef BASELINE
    assign {diag,recorded,err1,meta1,valid} = 0;
    assign {when_seen,saved_pc,saved_ins,which,win,hist,report_status} = 0;
    wire writing = dut.safe_rd_write || dut.mem_write_req;
`else
    wire writing = `CORE.protected_rd_write || `CORE.protected_mem_write;
`endif

    task check;
        input condition;
        input [511:0] message;
        begin
            if (condition !== 1'b1) begin
                errors = errors + 1;
                if (errors <= 12)
                    $display("FAIL trial=%0d pc=%0d src=%0d bit=%0d %0s",id,pc,src,pos,message);
            end
        end
    endtask

    task tick;
        begin
            #3 clk = 1;
            #5 clk = 0;
            #1;
        end
    endtask

    task load_image;
        integer i;
        begin
            rst = 1;
            prog = 0;
            tick;
            rst = 0;
            prog = 1;
            for (i=0; i<=dc+1; i=i+1) begin
                addr = i*4;
                word = image[i];
                #1;
                check(!prog_error,"programming");
                tick;
            end
            prog = 0;
            addr = 0;
            word = 0;
            #1;
            check(pc==0 && !recorded,"reset");
        end
    endtask

    task prepare;
        integer i;
        begin
            dst = src == 31 ? 30 : 31;
            for (i=0; i<=dc; i=i+1) image[i] = NOP;
            image[wc] = {12'd10,5'd0,3'd0,src,7'b0010011};
            image[vc] = {12'd0,src,3'd0,dst,7'b0010011};
            image[dc] = {12'd1,src,3'd0,dst,7'b0010011};
            image[dc+1] = 32'h0000006f;
        end
    endtask

    task pre_read;
        input inject;
        integer t;
        begin
            load_image;
            early = 0;
            for (t=0; t<=dc; t=t+1) begin
                if (t==ic) begin
                    check(`CORE.u_regfile.registers[src]==10 && `CORE.u_regfile.registers[dst]==10,
                          "prior validation");
                    if (inject) begin
                        `CORE.u_regfile.registers[src] = `CORE.u_regfile.registers[src] ^ (32'd1 << pos);
                        check(`CORE.u_regfile.registers[src]==(32'd10 ^ (32'd1 << pos)) &&
                              `CORE.u_regfile.parity[src]==(^32'd10),"data-only flip");
                    end
                end
                #1;
                check(pc==4*t && ins==image[t],"fetch");
                if (t<dc) begin
                    if (alarm === 1'b1) early=1;
                    check(!alarm,"premature alarm");
                    tick;
                end
            end
        end
    endtask

    task pair;
        reg [142:0] saved;
        reg [31:0] golden;
        begin
            start_errors=errors;
            prepare;
            pre_read(0);
            false_positive = early || (alarm === 1'b1);
            check(!alarm && writing,"control at read");
            tick;
            golden = `CORE.u_regfile.registers[dst];
            if (alarm === 1'b1) false_positive=1;
            check(!alarm && golden==11 && pc==4*(dc+1),"control result");
            control_ok = errors==start_errors;
            pre_read(1);
            hit=(fault===1'b1 && code===4'd3 && halted===1'b1);
            guarded=(writing===1'b0 && halted===1'b1);
            check(hit && guarded && !recorded,"parity and blocked writes");
            tick;
            guarded=guarded && (`CORE.u_regfile.registers[dst]===32'd10);
            sdc=control_ok && !early && (alarm===1'b0) && !hit &&
                ((^`CORE.u_regfile.registers[dst])!==1'bx) &&
                (`CORE.u_regfile.registers[dst]!=golden);
            check(guarded && halted && pc==4*dc && !sdc,"commit protection");
            actual=-1;
`ifdef BASELINE
            if (hit) actual=pc/4;
`else
            check(diag && recorded && err1 && !meta1 && which==src &&
                  saved_pc==pc && saved_ins==image[dc] && when_seen==dc,"diagnosis");
            if (recorded) actual=when_seen;
`endif
            saved=evidence;
            repeat (3) begin
                tick;
                check(halted && pc==4*dc && evidence==saved,"retention");
            end
            latency=actual-ic;
            available=(valid===1'b1);
            measured=available ? width : -1;
            lower=available ? actual-measured : -1;
            upper=available ? actual : -1;
            covers=available && ic>lower && ic<=upper;
            check(!available || covers,"interval containment");
            detected=detected+hit;
            controls=controls+control_ok;
            localized=localized+available;
            contained=contained+covers;
            observations=observations+1;
            $fdisplay(fd,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%03b,%03b,%0d,%0d,%0d,%0d,%0d,%0d",
                id,src,pos,wc,vc,ic,dc,actual,latency,hit,available,measured,lower,upper,covers,
                hist,report_status,guarded,sdc,control_ok,false_positive,early,errors-start_errors);
        end
    endtask

    task run_set;
        input integer series;
        integer size;
        reg [47:0] v;
        begin
            size=series==1 ? 992 : N;
            if (series==2) fd=$fopen("balanced.csv","w");
            else if (series==1) fd=$fopen("immediate.csv","w");
            else fd=$fopen("data.csv","w");
            if (!fd) begin $display("FAIL output file"); $finish; end
            $fdisplay(fd,"trial,register,bit,write_cycle,validation_cycle,injection_cycle,scheduled_detection,actual_detection,latency,detected,bounded,window,lower_bound,upper_bound,contained,history,status,writeback_protected,silent_corruption,control_pass,false_positive,early_alarm,errors");
            detected=0;
            controls=0;
            localized=0;
            contained=0;
            observations=0;
            for (k=0; k<size; k=k+1) begin
                id=k+1;
                if (series==1) begin
                    src=k/32+1;
                    pos=k%32;
                    wc=1;
                    vc=8+(k%8);
                    ic=vc+1;
                    dc=ic;
                end else begin
                    v=vectors[k];
                    if ((^v)===1'bx || v[47:40]<1 || v[47:40]>31 || v[39:32]>31 ||
                        v[31:24]>=v[23:16] || v[23:16]>=v[15:8] || v[15:8]>=v[7:0] ||
                        v[7:0]>62) begin $display("FAIL bad vector %0d",id); $finish; end
                    src=v[44:40]; pos=v[36:32];
                    wc=v[31:24]; vc=v[23:16]; ic=v[15:8]; dc=v[7:0];
                    if (series==2) begin
                        vc=16+((src+pos+k%8)%16);
                        ic=vc+1;
                        dc=ic+(v[7:0]-v[15:8]);
                    end
                end
                pair;
            end
            $fclose(fd);
            $display("series=%0d trials=%0d controls=%0d detected=%0d bounded=%0d contained=%0d errors=%0d",
                     series,observations,controls,detected,localized,contained,errors);
        end
    endtask

`ifdef META
    `include "metadata.vh"
`endif

    initial begin
        clk=0; rst=1; prog=0; word=0; addr=0; errors=0;
        $readmemh("fault_dataset.mem",vectors);
        run_set(0);
`ifdef COMPRESSED
        run_set(2);
`endif
        if (E==3) begin
            run_set(1);
`ifdef META
            metadata_sweep;
`endif
        end
        if (errors==0) $display("PASS matched campaign");
        else $display("FAIL total=%0d",errors);
        $finish;
    end
endmodule

