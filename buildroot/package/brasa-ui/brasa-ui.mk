################################################################################
#
# brasa-ui
#
################################################################################

BRASA_UI_VERSION = 0.20.4
BRASA_UI_SITE = $(BR2_EXTERNAL_AD5X_PATH)/../ui/brasa
BRASA_UI_SITE_METHOD = local
BRASA_UI_LICENSE = GPL-3.0-or-later
BRASA_UI_DEPENDENCIES = helixscreen python3 python-zeroconf

define BRASA_UI_INSTALL_TARGET_CMDS
	sh $(@D)/stage-image.sh "$(TARGET_DIR)"
endef

$(eval $(generic-package))
