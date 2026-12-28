namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Pricing.PriceList;

/// <summary>Test caller for #417 who maintains price list headers and only reads the lines.</summary>
permissionset 97957 "Inv Stg No Price Ln"
{
    Assignable = true;
    Caption = 'Inventory staged no price line', MaxLength = 30;
    Permissions =
        tabledata "Price List Header" = RIMD,
        tabledata "Price List Line" = R;
}
