namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Requisition;

/// <summary>Test caller rights for #351: read requisition line.</summary>
permissionset 97941 "Inv Ref2 Req"
{
    Assignable = true;
    Caption = 'Inventory read requisition lin', MaxLength = 30;
    Permissions =
        tabledata "Requisition Line" = R;
}
