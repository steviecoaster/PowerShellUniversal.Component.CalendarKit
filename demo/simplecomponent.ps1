$appParameters = @{
Title = 'User Group Meetings'
Content = {
function New-UDMeetingCard {
    [CmdletBinding()]
    Param(
        [Parameter()]
        [String]
        $Id = [Guid]::NewGuid().ToString(),

        [Parameter(Mandatory)]
        [String]
        $Title,

        [Parameter()]
        [DateTime]
        $Start = (Get-Date).AddDays(3).AddHours(12),

        [Parameter(Mandatory)]
        [String]
        $Description
    )

    $cardParameters = @{
        Title = 'Next user-group meeting.'
        Content = {
            $dateParameters = @{
                Text = $Start.ToString('dddd, MMMM d, yyyy h:mm tt')
                Variant = 'h6'
            }
            New-UDTypography @dateParameters
            $descriptionParameters = @{
                Text = 'Creating custom components in PowerShell Universal: start with native controls, then build a React-backed calendar.'
                Variant = 'body1'
            }
            New-UDTypography @descriptionParameters

            $buttonParameters = @{
                Id = 'meeting-details'
                Text = 'View details'
                OnClick = {
                    $modalParameters = @{
                        Header = {
                            $headingParameters = @{ Text = $Title; Variant = 'h6' }
                            New-UDTypography @headingParameters
                        }
                        Content = {
                            $detailsParameters = @{ Text = $Description; Variant = 'body1' }
                            New-UDTypography @detailsParameters
                        }
                        Footer = {
                            $closeParameters = @{
                                Text = 'Close'
                                OnClick = { Hide-UDModal }
                            }
                            New-UDButton @closeParameters
                        }
                    }
                    Show-UDModal @modalParameters
                }
            }
            New-UDButton @buttonParameters
        }
    }
    New-UDCard @cardParameters
}

$meetingDetails = @{
    Title = 'Having fun with PowerShell'
    Description = 'We will just banter about PowerShell and show some neat usage of the language'
}
New-UDMeetingCard @meetingDetails
}
}
New-UDApp @appParameters