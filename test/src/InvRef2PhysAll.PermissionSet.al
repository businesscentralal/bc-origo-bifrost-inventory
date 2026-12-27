namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Counting.Document;
using Microsoft.Inventory.Counting.Recording;

/// <summary>Test caller rights for #351: phys order all rights.</summary>
permissionset 97929 "Inv Ref2 PhysAll"
{
    Assignable = true;
    Caption = 'Inventory phys order all right', MaxLength = 30;
    Permissions =
        tabledata "Phys. Invt. Order Header" = RIMD,
        tabledata "Phys. Invt. Order Line" = RIMD,
        tabledata "Phys. Invt. Record Header" = RIMD,
        tabledata "Phys. Invt. Record Line" = RIMD;
}
