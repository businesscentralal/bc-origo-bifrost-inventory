namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Counting.Document;
using Microsoft.Inventory.Counting.Recording;

/// <summary>Test caller rights for #351: phys order no header.</summary>
permissionset 97946 "Inv Ref2 PhysNoHdr"
{
    Assignable = true;
    Caption = 'Inventory phys order no header', MaxLength = 30;
    Permissions =
        tabledata "Phys. Invt. Order Header" = R,
        tabledata "Phys. Invt. Order Line" = RIMD,
        tabledata "Phys. Invt. Record Header" = RIMD,
        tabledata "Phys. Invt. Record Line" = RIMD;
}
