set block [ord::get_db_block]
set arch [file tail [file dirname $::env(RESULTS_DIR)]]
set protected_cells {}

proc upgrade_cell {name old_type new_type} {
    global protected_cells

    set block [ord::get_db_block]
    set inst [$block findInst $name]

    if {$inst eq "NULL"} {
        error "Instance missing $name"
    }

    set old [$inst getMaster]
    set lib [$old getLib]
    set new [$lib findMaster $new_type]

    if {[$old getName] ne $old_type} {
        error "Unexpected master for $name: [$old getName]"
    }

    if {$new eq "NULL"} {
        error "Master unavailable $new_type"
    }

    $inst swapMaster $new

    if {[[$inst getMaster] getName] ne $new_type} {
        error "Replacement failed for $name"
    }

    lappend protected_cells $name

    puts "V3 UPGRADED $name TO $new_type"
}

puts "========================================"
puts "GLASSBOX TARGETED ECO V3"
puts "ARCHITECTURE = $arch"
puts "========================================"

switch $arch {
    rv32_B {
        upgrade_cell _61439_ \
            sky130_fd_sc_hd__nand2_1 \
            sky130_fd_sc_hd__nand2_2
    }

    rv32_E {
        upgrade_cell _50584_ \
            sky130_fd_sc_hd__nand2_2 \
            sky130_fd_sc_hd__nand2_4

        upgrade_cell _33972_ \
            sky130_fd_sc_hd__o2111ai_1 \
            sky130_fd_sc_hd__o2111ai_2
    }

    rv32_C {
        upgrade_cell place5859 \
            sky130_fd_sc_hd__buf_12 \
            sky130_fd_sc_hd__buf_16

        set driver [$block findInst place5859]
        set original_net [$block findNet net5858]

        if {$original_net eq "NULL"} {
            error "Original net unavailable"
        }

        if {[[[$driver findITerm X] getNet] getName] ne "net5858"} {
            error "Unexpected driver connection"
        }

        set targets {
            _57987_
            _57813_
            _58625_
            _58361_
            _57897_
            _58458_
            _58148_
            _58539_
            _57986_
            _57812_
            _57896_
            _58360_
            _58350_
        }

        set target_pins {}

        foreach name $targets {
            set inst [$block findInst $name]

            if {$inst eq "NULL"} {
                error "Missing target $name"
            }

            set pin [$inst findITerm C]

            if {$pin eq "NULL"} {
                error "Missing input pin $name/C"
            }

            set connection [$pin getNet]

            if {$connection eq "NULL"} {
                error "Disconnected input $name/C"
            }

            if {[$connection getName] ne "net5858"} {
                error "Unexpected connection $name/C"
            }

            lappend target_pins $pin
        }

        set lib [[$driver getMaster] getLib]
        set master [$lib findMaster sky130_fd_sc_hd__buf_8]

        if {$master eq "NULL"} {
            error "Buffer master unavailable"
        }

        if {[$block findInst V3_SPLIT_BUF] ne "NULL"} {
            error "Buffer already exists"
        }

        if {[$block findNet V3_SPLIT_NET] ne "NULL"} {
            error "Net already exists"
        }

        set buffer [odb::dbInst_create $block $master V3_SPLIT_BUF]
        set new_net [odb::dbNet_create $block V3_SPLIT_NET]

        if {$buffer eq "NULL" || $new_net eq "NULL"} {
            error "ECO creation failed"
        }

        set dbu [$block getDbUnitsPerMicron]
        set x [expr {round(1062.92 * $dbu)}]
        set y [expr {round(589.82 * $dbu)}]

        $buffer setLocation $x $y
        $buffer setPlacementStatus PLACED

        [$buffer findITerm A] connect $original_net
        [$buffer findITerm X] connect $new_net

        foreach pin $target_pins {
            $pin disconnect
            $pin connect $new_net
        }

        foreach pin $target_pins {
            if {[[$pin getNet] getName] ne "V3_SPLIT_NET"} {
                error "Fanout split verification failed"
            }
        }

        lappend protected_cells V3_SPLIT_BUF

        puts "V3 BUFFER INSERTED"
        puts "V3 LOADS MOVED = [llength $target_pins]"
        puts "V3 FANOUT SPLIT VERIFIED"
    }

    default {
        error "Unexpected architecture $arch"
    }
}

global_connect

detailed_placement

check_placement -verbose

foreach name $protected_cells {
    set_dont_touch [get_cells $name]
}

puts "========================================"
puts "V3 TARGETED ECO APPLIED SUCCESSFULLY"
puts "========================================"
