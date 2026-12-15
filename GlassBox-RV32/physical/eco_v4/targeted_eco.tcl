set block [ord::get_db_block]
set protected_cells {}

proc upgrade_cell {name old_type new_type} {
    global protected_cells

    set block [ord::get_db_block]
    set inst [$block findInst $name]

    if {$inst eq "NULL"} {
        error "Missing instance $name"
    }

    set old [$inst getMaster]
    set lib [$old getLib]
    set new [$lib findMaster $new_type]

    if {[$old getName] ne $old_type} {
        error "Unexpected master for $name: [$old getName]"
    }

    if {$new eq "NULL"} {
        error "Replacement unavailable $new_type"
    }

    $inst swapMaster $new

    if {[[$inst getMaster] getName] ne $new_type} {
        error "Replacement failed"
    }

    lappend protected_cells $name

    puts "V4 UPGRADED $name TO $new_type"
}

puts "========================================"
puts "ARCHITECTURE B TARGETED ECO V4"
puts "========================================"

upgrade_cell _61439_ \
    sky130_fd_sc_hd__nand2_1 \
    sky130_fd_sc_hd__nand2_2

upgrade_cell _61501_ \
    sky130_fd_sc_hd__xnor2_1 \
    sky130_fd_sc_hd__xnor2_2

upgrade_cell _61509_ \
    sky130_fd_sc_hd__xnor2_1 \
    sky130_fd_sc_hd__xnor2_2

global_connect

detailed_placement

check_placement -verbose

foreach name $protected_cells {
    set_dont_touch [get_cells $name]
}

puts "========================================"
puts "V4 TARGETED ECO APPLIED SUCCESSFULLY"
puts "========================================"
