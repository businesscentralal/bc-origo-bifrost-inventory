namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Counting.Document;
using Microsoft.Inventory.Counting.Recording;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Location;

/// <summary>Test caller with native journal write access and no Bifrost posting token.</summary>
permissionset 96936 "Inv Phys Native Test"
{
    Assignable = true;
    Caption = 'Inventory physical native test', MaxLength = 30;
    Permissions = tabledata "Item Journal Line" = RIMD,
                  tabledata Location = R,
                  tabledata "Phys. Invt. Order Header" = RIMD,
                  tabledata "Phys. Invt. Order Line" = RIMD,
                  tabledata "Phys. Invt. Record Header" = RIMD,
                  tabledata "Phys. Invt. Record Line" = RIMD;
}
