namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Tracking;
using Microsoft.Sales.Document;

/// <summary>Test caller rights for #351: read reservation entry.</summary>
permissionset 97925 "Inv Ref2 Reserv"
{
    Assignable = true;
    Caption = 'Inventory read reservation ent', MaxLength = 30;
    Permissions =
        tabledata "Reservation Entry" = R,
        tabledata "Sales Line" = RIMD;
}
