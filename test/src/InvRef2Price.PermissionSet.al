namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Pricing.PriceList;

/// <summary>Test caller rights for #351: read price list header.</summary>
permissionset 97949 "Inv Ref2 Price"
{
    Assignable = true;
    Caption = 'Inventory read price list head', MaxLength = 30;
    Permissions =
        tabledata "Price List Header" = R,
        tabledata "Price List Line" = RIMD;
}
