    task metadata_sweep;
        integer r, phase, age, b, combined, alarms, bad_bounds, trials;
        reg [`META-1:0] prior, dirty, expected;
        reg seen, hold_req, wrong;
        begin
            wc=0; vc=1; ic=2; pos=0;
            fd=$fopen("metadata.csv","w");
            if (!fd) begin $display("FAIL metadata output"); $finish; end
            $fdisplay(fd,"trial,register,age,read_cycle,metadata_bit,with_data_flip,prior,dirty,metadata_alarm,data_alarm,halt,blocked,valid,window,misleading,status,errors");
            alarms=0; bad_bounds=0; trials=0;
            for (r=1;r<=31;r=r+1)
            for (age=0;age<=2;age=age+1)
            for (phase=2;phase<=7;phase=phase+1) begin
                src=r;
                dc=8*age+phase;
                prepare;
                for (combined=0;combined<=1;combined=combined+1)
                for (b=-1;b<`META;b=b+1) begin
                    id=trials+1;
                    start_errors=errors;
                    pre_read(combined!=0);
                    prior=`STORE[src];
                    if (`META==3)
                        expected=age==0 ? 5 : age==1 ? 3 : 0;
                    else
                        expected=age==0 ? 2 : age==1 ? 1 : 0;
                    check(prior==expected,"history setup");
                    dirty=prior;
                    if (b>=0) begin
                        dirty[b]=~dirty[b];
                        `STORE[src]=dirty;
                    end
                    #1;
                    check(`STORE[src]==dirty,"metadata flip");
                    hold_req=(halted===1'b1 && writing===1'b0);
                    tick;
                    seen=(recorded===1'b1 && meta1===1'b1);
                    wrong=combined && valid && !(dc>=ic && dc-ic<width);
                    check(err1==combined && !early,"data alarm classification");
                    check(seen==(b>=0 && `META==3),"metadata alarm classification");
                    check(recorded==(combined || seen) && halted==recorded &&
                          hold_req==recorded,"halt and commit control");
                    if (recorded)
                        check(which==src && when_seen==dc && pc==dc*4 &&
                              `CORE.u_regfile.registers[dst]==10,"fault identity and destination");
                    else
                        check(`CORE.u_regfile.registers[dst]==11 && pc==(dc+1)*4,"normal commit");
                    if (seen)
                        check(!valid && width==0 && report_status==4,"reject compromised evidence");
                    if (b<0 && combined)
                        check(valid==(age<2) && !wrong,"reference localization");
                    if (!combined)
                        check(!valid,"metadata alone cannot localize data");
                    trials=trials+1;
                    alarms=alarms+seen;
                    bad_bounds=bad_bounds+wrong;
                    $fdisplay(fd,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%03b,%0d",
                        trials,src,age,dc,b,combined,prior,dirty,seen,err1,halted,
                        hold_req,valid,width,wrong,report_status,errors-start_errors);
                end
            end
            $fclose(fd);
            $display("metadata incl. references trials=%0d alarms=%0d misleading=%0d errors=%0d",
                     trials,alarms,bad_bounds,errors);
        end
    endtask
